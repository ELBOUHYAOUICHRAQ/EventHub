
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/query-service/src/main/java/com/eventhub/query"

# ==========================================
# 1. Catalog Projection Port
# ==========================================

@'
package com.eventhub.query.application.port.out;

import tools.jackson.databind.JsonNode;
import java.time.Instant;

public interface CatalogProjectionPort {

    void updateEvent(JsonNode payload, Instant time);

    void updateTicket(JsonNode payload, Instant time);
}
'@ | Set-Content `
    "$base/application/port/out/CatalogProjectionPort.java" `
    -Encoding ASCII

# ==========================================
# 2. PostgreSQL Catalog Adapter
# ==========================================

@'
package com.eventhub.query.infrastructure.adapter.out.persistence;

import com.eventhub.query.application.port.out.CatalogProjectionPort;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import tools.jackson.databind.JsonNode;

import java.time.Instant;
import java.sql.Timestamp;
import java.util.UUID;
import java.math.BigDecimal;

@Repository
public class CatalogProjectionAdapter
        implements CatalogProjectionPort {

    private final JdbcTemplate jdbc;

    public CatalogProjectionAdapter(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public void updateEvent(JsonNode p, Instant time) {

        jdbc.update("""
            INSERT INTO event_read_model (
                id, organizer_id, title,
                description, city, venue,
                category, status, start_date,
                end_date, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)

            ON CONFLICT (id) DO UPDATE SET
                organizer_id = EXCLUDED.organizer_id,
                title = EXCLUDED.title,
                description = EXCLUDED.description,
                city = EXCLUDED.city,
                venue = EXCLUDED.venue,
                category = EXCLUDED.category,
                status = EXCLUDED.status,
                start_date = EXCLUDED.start_date,
                end_date = EXCLUDED.end_date,
                updated_at = EXCLUDED.updated_at

            WHERE EXCLUDED.updated_at >=
                  event_read_model.updated_at
            """,

            UUID.fromString(p.get("id").asText()),
            UUID.fromString(p.get("organizerId").asText()),
            p.get("title").asText(),
            p.get("description").asText(),
            p.get("city").asText(),
            p.get("venue").asText(),
            p.get("category").asText(),
            p.get("status").asText(),
            timestamp(p.get("startDate")),
            timestamp(p.get("endDate")),
            Timestamp.from(time)
        );
    }

    @Override
    public void updateTicket(JsonNode p, Instant time) {

        jdbc.update("""
            INSERT INTO ticket_type_read_model (
                id, event_id, name,
                price, capacity,
                available_quantity, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?)

            ON CONFLICT (id) DO UPDATE SET
                event_id = EXCLUDED.event_id,
                name = EXCLUDED.name,
                price = EXCLUDED.price,
                capacity = EXCLUDED.capacity,
                available_quantity =
                    EXCLUDED.available_quantity,
                updated_at = EXCLUDED.updated_at

            WHERE EXCLUDED.updated_at >=
                  ticket_type_read_model.updated_at
            """,

            UUID.fromString(p.get("id").asText()),
            UUID.fromString(p.get("eventId").asText()),
            p.get("name").asText(),
            new BigDecimal(p.get("price").asText()),
            p.get("capacity").asInt(),
            p.get("availableQuantity").asInt(),
            Timestamp.from(time)
        );
    }

    private Timestamp timestamp(JsonNode value) {

        if (value.isNumber()) {

            BigDecimal number =
                new BigDecimal(value.asText());

            long seconds = number.longValue();

            long nanos = number
                .subtract(BigDecimal.valueOf(seconds))
                .movePointRight(9)
                .longValue();

            return Timestamp.from(
                Instant.ofEpochSecond(seconds, nanos)
            );
        }

        return Timestamp.from(
            Instant.parse(value.asText())
        );
    }
}
'@ | Set-Content `
    "$base/infrastructure/adapter/out/persistence/CatalogProjectionAdapter.java" `
    -Encoding ASCII

# ==========================================
# 3. Connect ProjectionService
# ==========================================

$path = "$base/application/usecase/ProjectionService.java"

$content = Get-Content $path -Raw

if (-not $content.Contains("CatalogProjectionPort catalog")) {

    $content = $content.Replace(
        "private final ProcessedMessagePort processed;",
        "private final ProcessedMessagePort processed;`n    private final CatalogProjectionPort catalog;"
    )

    $content = [regex]::Replace(
        $content,
        'ProcessedMessagePort processed\s*\)',
        "ProcessedMessagePort processed,`n        CatalogProjectionPort catalog`n    )"
    )

    $content = $content.Replace(
        "this.processed = processed;",
        "this.processed = processed;`n        this.catalog = catalog;"
    )

    $content = $content.Replace(
        "switch (key) {",
        "switch (key) {"
    )

    $position = $content.IndexOf("switch (key) {")

    if ($position -lt 0) {
        throw "Projection switch not found"
    }

    $position += "switch (key) {".Length

    $cases = @'


            case "event.snapshot" ->
                catalog.updateEvent(payload, occurredAt);

            case "ticket-type.snapshot" ->
                catalog.updateTicket(payload, occurredAt);

'@

    $content = $content.Insert($position, $cases)

    Set-Content $path $content -Encoding ASCII
}

Write-Host "PASS: CATALOG PROJECTIONS GENERATED" `
    -ForegroundColor Green
