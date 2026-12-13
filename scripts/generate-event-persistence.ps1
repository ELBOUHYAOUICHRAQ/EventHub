
# EventHub - Persistence Layer Generator
# Author: Ichraq Elbouhyaoui

$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/event-service/src/main/java/com/eventhub/event"

$pkg = "com.eventhub.event"

$persistence = "$pkg.infrastructure.adapter.out.persistence"

function New-JavaFile {
    param(
        [string]$Path,
        [string]$Content
    )

    $fullPath = Join-Path $base $Path

    if (Test-Path $fullPath) {
        Write-Host "Already exists: $Path" -ForegroundColor Yellow
        return
    }

    New-Item -ItemType Directory `
        -Path (Split-Path $fullPath) `
        -Force | Out-Null

    Set-Content -Path $fullPath `
        -Value $Content -Encoding ASCII

    Write-Host "Created: $Path" -ForegroundColor Green
}

function To-SnakeCase {
    param([string]$Name)

    return [regex]::Replace(
        $Name,
        '([a-z0-9])([A-Z])',
        '$1_$2'
    ).ToLower()
}

$models = @(
    @{Name="Event"; Table="events"},
    @{Name="TicketType"; Table="ticket_types"},
    @{Name="Reservation"; Table="reservations"},
    @{Name="InventoryRestoration"; Table="inventory_restorations"}
)

foreach ($model in $models) {

    $name = $model.Name
    $table = $model.Table

    $source = Get-Content `
        "$base/domain/model/$name.java" -Raw

    $pattern = "(?s)public\s+record\s+$name\s*\((.*?)\)\s*\{"

    $recordMatch = [regex]::Match($source, $pattern)

    if (-not $recordMatch.Success) {
        throw "Cannot read record: $name"
    }

    $fields = @()

    foreach ($part in ($recordMatch.Groups[1].Value -split ",")) {

        $fieldMatch = [regex]::Match(
            $part.Trim(),
            '^(\w+)\s+(\w+)$'
        )

        if (-not $fieldMatch.Success) {
            throw "Cannot parse field: $part"
        }

        $fields += @{
            Type = $fieldMatch.Groups[1].Value
            Name = $fieldMatch.Groups[2].Value
        }
    }

    $entityFields = @()
    $accessors = @()
    $mapperSetters = @()
    $mapperArguments = @()

    foreach ($field in $fields) {

        $type = $field.Type
        $fieldName = $field.Name
        $column = To-SnakeCase $fieldName

        $capital = $fieldName.Substring(0,1).ToUpper() `
            + $fieldName.Substring(1)

        $annotations = @()

        if ($fieldName -eq "id") {
            $annotations += "    @Id"
        }

        if ($type -match "Status$") {
            $annotations += "    @Enumerated(EnumType.STRING)"
        }

        $nullable = "false"

        if ($fieldName -eq "paymentStartedAt") {
            $nullable = "true"
        }

        $columnOptions = "name = `"$column`", nullable = $nullable"

        if ($type -eq "BigDecimal") {
            $columnOptions += ", precision = 12, scale = 2"
        }

        if ($fieldName -eq "description") {
            $columnOptions += ", columnDefinition = `"TEXT`""
        }

        if ($fieldName -eq "currency") {
            $columnOptions += ", length = 3"
        }

        if ($fieldName -eq "status") {
            $columnOptions += ", length = 30"
        }

        if ($fieldName -in @("city","category")) {
            $columnOptions += ", length = 100"
        }

        if ($fieldName -eq "name") {
            $columnOptions += ", length = 150"
        }

        $annotations += "    @Column($columnOptions)"

        $entityFields += (
            ($annotations -join "`n") +
            "`n    private $type $fieldName;"
        )

        $accessors += @"
    public $type get$capital() {
        return $fieldName;
    }

    public void set$capital($type $fieldName) {
        this.$fieldName = $fieldName;
    }
"@

        $mapperSetters += `
            "        entity.set$capital(domain.$fieldName());"

        $mapperArguments += `
            "            entity.get$capital()"
    }

    $fieldCode = $entityFields -join "`n`n"
    $accessorCode = $accessors -join "`n`n"
    $setterCode = $mapperSetters -join "`n"
    $argumentCode = $mapperArguments -join ",`n"

    # ======================================
    # 1. JPA Entity
    # ======================================

    New-JavaFile `
        "infrastructure/adapter/out/persistence/entity/${name}JpaEntity.java" @"
package $persistence.entity;

import $pkg.domain.model.*;
import jakarta.persistence.*;
import java.util.UUID;
import java.time.Instant;
import java.math.BigDecimal;

@Entity
@Table(name = "$table")
public class ${name}JpaEntity {

$fieldCode

    public ${name}JpaEntity() {
    }

$accessorCode
}
"@

    # ======================================
    # 2. Spring Data Repository
    # ======================================

    $extraMethods = ""

    if ($name -eq "Event") {

        $extraMethods = @'
    List<EventJpaEntity> findByOrganizerId(UUID organizerId);

    List<EventJpaEntity> findByStatus(EventStatus status);
'@
    }

    if ($name -eq "TicketType") {

        $extraMethods = @'
    List<TicketTypeJpaEntity> findByEventId(UUID eventId);

    boolean existsByEventId(UUID eventId);
'@
    }

    if ($name -eq "Reservation") {

        $extraMethods = @'
    Optional<ReservationJpaEntity> findByOrderIdAndTicketTypeId(
        UUID orderId, UUID ticketTypeId
    );

    List<ReservationJpaEntity> findByOrderId(UUID orderId);

    List<ReservationJpaEntity> findByStatusAndExpiresAtLessThanEqual(
        ReservationStatus status, Instant now
    );
'@
    }

    if ($name -eq "InventoryRestoration") {

        $extraMethods = @'
    boolean existsByCancellationIdAndTicketTypeId(
        UUID cancellationId, UUID ticketTypeId
    );
'@
    }

    $lockMethod = ""

    if ($name -ne "InventoryRestoration") {

        $lockMethod = @"
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select e from ${name}JpaEntity e where e.id = :id")
    Optional<${name}JpaEntity> findByIdForUpdate(
        @Param("id") UUID id
    );
"@
    }

    New-JavaFile `
        "infrastructure/adapter/out/persistence/repository/${name}JpaRepository.java" @"
package $persistence.repository;

import $persistence.entity.${name}JpaEntity;
import $pkg.domain.model.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;

import java.util.UUID;
import java.util.List;
import java.util.Optional;
import java.time.Instant;

public interface ${name}JpaRepository
        extends JpaRepository<${name}JpaEntity, UUID> {

$extraMethods

$lockMethod
}
"@

    # ======================================
    # 3. Domain Mapper
    # ======================================

    New-JavaFile `
        "infrastructure/adapter/out/persistence/mapper/${name}Mapper.java" @"
package $persistence.mapper;

import $pkg.domain.model.$name;
import $persistence.entity.${name}JpaEntity;

public final class ${name}Mapper {

    private ${name}Mapper() {
    }

    public static ${name}JpaEntity toEntity($name domain) {

        ${name}JpaEntity entity = new ${name}JpaEntity();

$setterCode

        return entity;
    }

    public static $name toDomain(${name}JpaEntity entity) {

        return new $name(
$argumentCode
        );
    }
}
"@

    # ======================================
    # 4. Output Port
    # ======================================

    $portLockMethod = ""

    if ($name -ne "InventoryRestoration") {
        $portLockMethod = "    Optional<$name> findByIdForUpdate(UUID id);"
    }

    New-JavaFile `
        "application/port/out/${name}RepositoryPort.java" @"
package $pkg.application.port.out;

import $pkg.domain.model.$name;

import java.util.UUID;
import java.util.List;
import java.util.Optional;

public interface ${name}RepositoryPort {

    $name save($name domain);

    Optional<$name> findById(UUID id);

    List<$name> findAll();

$portLockMethod
}
"@

    # ======================================
    # 5. Persistence Adapter
    # ======================================

    $adapterLockMethod = ""

    if ($name -ne "InventoryRestoration") {

        $adapterLockMethod = @"
    @Override
    public Optional<$name> findByIdForUpdate(UUID id) {
        return repository.findByIdForUpdate(id)
                .map(${name}Mapper::toDomain);
    }
"@
    }

    New-JavaFile `
        "infrastructure/adapter/out/persistence/${name}PersistenceAdapter.java" @"
package $persistence;

import $pkg.domain.model.$name;
import $pkg.application.port.out.${name}RepositoryPort;
import $persistence.entity.${name}JpaEntity;
import $persistence.repository.${name}JpaRepository;
import $persistence.mapper.${name}Mapper;

import org.springframework.stereotype.Repository;

import java.util.UUID;
import java.util.List;
import java.util.Optional;

@Repository
public class ${name}PersistenceAdapter
        implements ${name}RepositoryPort {

    private final ${name}JpaRepository repository;

    public ${name}PersistenceAdapter(
            ${name}JpaRepository repository
    ) {
        this.repository = repository;
    }

    @Override
    public $name save($name domain) {

        ${name}JpaEntity entity =
                ${name}Mapper.toEntity(domain);

        return ${name}Mapper.toDomain(
                repository.save(entity)
        );
    }

    @Override
    public Optional<$name> findById(UUID id) {

        return repository.findById(id)
                .map(${name}Mapper::toDomain);
    }

    @Override
    public List<$name> findAll() {

        return repository.findAll()
                .stream()
                .map(${name}Mapper::toDomain)
                .toList();
    }

$adapterLockMethod
}
"@
}

Write-Host ""
Write-Host "========================================"
Write-Host "Persistence layer generated successfully" `
    -ForegroundColor Green
Write-Host "========================================"
