
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root "backend/event-service/src/main/java/com/eventhub/event/infrastructure/adapter/out/persistence"

$models = @("Event", "TicketType", "Reservation")

foreach ($model in $models) {

    $path = Join-Path $base "${model}PersistenceAdapter.java"

    $content = Get-Content $path -Raw

    if ($content.Contains("entityManager.refresh(")) {
        Write-Host "$model : Already corrected" -ForegroundColor Yellow
        continue
    }

    $oldMethod = "return repository.findByIdForUpdate(id)"

    if (-not $content.Contains($oldMethod)) {
        throw "Cannot locate lock method in $path"
    }

    $imports = @"
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import jakarta.persistence.LockModeType;

"@

    if (-not $content.Contains("import jakarta.persistence.EntityManager;")) {
        $content = $content.Replace(
            "import org.springframework.stereotype.Repository;",
            "$imports`nimport org.springframework.stereotype.Repository;"
        )
    }

    $field = @"
    @PersistenceContext
    private EntityManager entityManager;

"@

    if (-not $content.Contains("private EntityManager entityManager;")) {
        $content = $content.Replace(
            "    private final ${model}JpaRepository repository;",
            "$field`n    private final ${model}JpaRepository repository;"
        )
    }

    $pattern = 'return repository\.findByIdForUpdate\(id\)\s*\.map\(' + $model + 'Mapper::toDomain\);'

    $replacement = @"
return repository.findByIdForUpdate(id)
            .map(entity -> {
                entityManager.refresh(
                    entity,
                    LockModeType.PESSIMISTIC_WRITE
                );
                return ${model}Mapper.toDomain(entity);
            });
"@

    if (-not [regex]::IsMatch($content, $pattern)) {
        throw "Cannot replace lock method in $path"
    }

    $content = [regex]::Replace(
        $content,
        $pattern,
        $replacement
    )

    Set-Content -Path $path -Value $content -Encoding ASCII

    Write-Host "$model : Lock corrected" -ForegroundColor Green
}

Write-Host "All persistence locks corrected" -ForegroundColor Cyan
