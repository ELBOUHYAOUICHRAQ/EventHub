
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/query-service/src/main/java/com/eventhub/query"

function Write-Java {
    param(
        [string]$Path,
        [string]$Content
    )

    $fullPath = Join-Path $base $Path

    New-Item -ItemType Directory `
        -Path (Split-Path $fullPath) `
        -Force | Out-Null

    if (Test-Path $fullPath) {
        throw "File already exists: $fullPath"
    }

    Set-Content -Path $fullPath `
        -Value $Content -Encoding ASCII

    Write-Host "Created: $Path" -ForegroundColor Green
}

# ==========================================
# 1. Projection Repository Port
# ==========================================

Write-Java "application/port/out/ProjectionPort.java" @'
package com.eventhub.query.application.port.out;

import java.util.UUID;
import java.time.Instant;
import java.math.BigDecimal;

public interface ProjectionPort {

    void updateOrder(
        UUID orderId,
        UUID eventId,
        UUID attendeeId,
        BigDecimal amount,
        String currency,
        String status,
        Instant occurredAt
    );

    void updatePayment(
        UUID paymentId,
        UUID orderId,
        BigDecimal amount,
        String currency,
        String status,
        String providerReference,
        String reason,
        Instant occurredAt
    );

    void updateReservation(
        UUID reservationId,
        UUID orderId,
        UUID ticketTypeId,
        Integer quantity,
        String status,
        Instant expiresAt,
        Instant occurredAt
    );
}
'@

# ==========================================
# 2. PostgreSQL Projection Adapter
# ==========================================

Write-Java "infrastructure/adapter/out/persistence/PostgresProjectionAdapter.java" @'
package com.eventhub.query.infrastructure.adapter.out.persistence;

import com.eventhub.query.application.port.out.ProjectionPort;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.UUID;
import java.time.Instant;
import java.sql.Timestamp;
import java.math.BigDecimal;

@Repository
public class PostgresProjectionAdapter
        implements ProjectionPort {

    private final JdbcTemplate jdbc;

    public PostgresProjectionAdapter(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public void updateOrder(
        UUID orderId,
        UUID eventId,
        UUID attendeeId,
        BigDecimal amount,
        String currency,
        String status,
        Instant occurredAt
    ) {

        jdbc.update("""
            INSERT INTO order_read_model (
                id, event_id, attendee_id,
                total_amount, currency, status, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT (id) DO UPDATE SET
                event_id = COALESCE(
                    EXCLUDED.event_id,
                    order_read_model.event_id
                ),
                attendee_id = COALESCE(
                    EXCLUDED.attendee_id,
                    order_read_model.attendee_id
                ),
                total_amount = COALESCE(
                    EXCLUDED.total_amount,
                    order_read_model.total_amount
                ),
                currency = COALESCE(
                    EXCLUDED.currency,
                    order_read_model.currency
                ),
                status = EXCLUDED.status,
                updated_at = EXCLUDED.updated_at
            WHERE EXCLUDED.updated_at >=
                  order_read_model.updated_at
            """,
            orderId, eventId, attendeeId,
            amount, currency, status,
            Timestamp.from(occurredAt)
        );
    }

    @Override
    public void updatePayment(
        UUID paymentId,
        UUID orderId,
        BigDecimal amount,
        String currency,
        String status,
        String providerReference,
        String reason,
        Instant occurredAt
    ) {

        jdbc.update("""
            INSERT INTO payment_read_model (
                id, order_id, amount, currency,
                status, provider_reference,
                failure_reason, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT (id) DO UPDATE SET
                amount = COALESCE(
                    EXCLUDED.amount,
                    payment_read_model.amount
                ),
                currency = COALESCE(
                    EXCLUDED.currency,
                    payment_read_model.currency
                ),
                status = EXCLUDED.status,
                provider_reference = COALESCE(
                    EXCLUDED.provider_reference,
                    payment_read_model.provider_reference
                ),
                failure_reason = EXCLUDED.failure_reason,
                updated_at = EXCLUDED.updated_at
            WHERE EXCLUDED.updated_at >=
                  payment_read_model.updated_at
            """,
            paymentId, orderId, amount, currency,
            status, providerReference, reason,
            Timestamp.from(occurredAt)
        );
    }

    @Override
    public void updateReservation(
        UUID reservationId,
        UUID orderId,
        UUID ticketTypeId,
        Integer quantity,
        String status,
        Instant expiresAt,
        Instant occurredAt
    ) {

        jdbc.update("""
            INSERT INTO reservation_read_model (
                id, order_id, ticket_type_id,
                quantity, status, expires_at, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT (id) DO UPDATE SET
                ticket_type_id = COALESCE(
                    EXCLUDED.ticket_type_id,
                    reservation_read_model.ticket_type_id
                ),
                quantity = COALESCE(
                    EXCLUDED.quantity,
                    reservation_read_model.quantity
                ),
                status = EXCLUDED.status,
                expires_at = COALESCE(
                    EXCLUDED.expires_at,
                    reservation_read_model.expires_at
                ),
                updated_at = EXCLUDED.updated_at
            WHERE EXCLUDED.updated_at >=
                  reservation_read_model.updated_at
            """,
            reservationId, orderId, ticketTypeId,
            quantity, status,
            expiresAt == null
                ? null : Timestamp.from(expiresAt),
            Timestamp.from(occurredAt)
        );
    }
}
'@

# ==========================================
# 3. Projection Service
# ==========================================

Write-Java "application/usecase/ProjectionService.java" @'
package com.eventhub.query.application.usecase;

import com.eventhub.query.application.port.out.*;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import tools.jackson.databind.JsonNode;

import java.util.UUID;
import java.time.Instant;
import java.math.BigDecimal;

@Service
public class ProjectionService {

    private final ProjectionPort projections;
    private final ProcessedMessagePort processed;

    public ProjectionService(
        ProjectionPort projections,
        ProcessedMessagePort processed
    ) {
        this.projections = projections;
        this.processed = processed;
    }

    @Transactional
    public void project(String key, JsonNode message) {

        UUID messageId = requiredUuid(
            message, "messageId"
        );

        if (message.path("schemaVersion").asInt() != 1) {
            throw new IllegalArgumentException(
                "Unsupported schema version"
            );
        }

        JsonNode payload = message.get("payload");

        if (payload == null || !payload.isObject()) {
            throw new IllegalArgumentException(
                "Missing event payload"
            );
        }

        Instant occurredAt = Instant.parse(
            requiredText(message, "occurredAt")
        );

        if (!processed.register(messageId)) {
            return;
        }

        switch (key) {

            case "order.confirmed",
                 "order.failed",
                 "order.cancelled",
                 "order.refunded" ->
                projectOrder(key, payload, occurredAt);

            case "payment.succeeded",
                 "payment.failed",
                 "payment.unknown" ->
                projectPayment(key, payload, occurredAt);

            case "reservation.held",
                 "reservation.payment-started",
                 "reservation.confirmed",
                 "reservation.released",
                 "reservation.expired" ->
                projectReservation(
                    key, payload, occurredAt
                );

            default -> throw new IllegalArgumentException(
                "Unsupported projection event: " + key
            );
        }
    }

    private void projectOrder(
        String key,
        JsonNode p,
        Instant time
    ) {

        String status = switch (key) {
            case "order.confirmed" -> "CONFIRMED";
            case "order.failed" -> "FAILED";
            case "order.cancelled" -> "CANCELLED";
            case "order.refunded" -> "REFUNDED";
            default -> throw new IllegalArgumentException(key);
        };

        projections.updateOrder(
            requiredUuid(p, "orderId"),
            optionalUuid(p, "eventId"),
            optionalUuid(p, "attendeeId"),
            decimal(p, "amount"),
            text(p, "currency"),
            status,
            time
        );
    }

    private void projectPayment(
        String key,
        JsonNode p,
        Instant time
    ) {

        String status = switch (key) {
            case "payment.succeeded" -> "SUCCEEDED";
            case "payment.failed" -> "FAILED";
            case "payment.unknown" -> "UNKNOWN";
            default -> throw new IllegalArgumentException(key);
        };

        projections.updatePayment(
            requiredUuid(p, "paymentId"),
            requiredUuid(p, "orderId"),
            decimal(p, "amount"),
            text(p, "currency"),
            status,
            text(p, "providerReference"),
            text(p, "reason"),
            time
        );
    }

    private void projectReservation(
        String key,
        JsonNode p,
        Instant time
    ) {

        String status = switch (key) {
            case "reservation.held" -> "HELD";
            case "reservation.payment-started" ->
                "PAYMENT_PENDING";
            case "reservation.confirmed" -> "CONFIRMED";
            case "reservation.released" -> "RELEASED";
            case "reservation.expired" -> "EXPIRED";
            default -> throw new IllegalArgumentException(key);
        };

        String expiresAt = text(p, "expiresAt");

        projections.updateReservation(
            requiredUuid(p, "reservationId"),
            requiredUuid(p, "orderId"),
            optionalUuid(p, "ticketTypeId"),
            p.hasNonNull("quantity")
                ? p.get("quantity").asInt() : null,
            status,
            expiresAt == null
                ? null : Instant.parse(expiresAt),
            time
        );
    }

    private String text(JsonNode p, String field) {
        return p.hasNonNull(field)
            ? p.get(field).asText() : null;
    }

    private String requiredText(
        JsonNode p, String field
    ) {
        String value = text(p, field);

        if (value == null || value.isBlank()) {
            throw new IllegalArgumentException(
                "Missing field: " + field
            );
        }

        return value;
    }

    private UUID requiredUuid(
        JsonNode p, String field
    ) {
        return UUID.fromString(requiredText(p, field));
    }

    private UUID optionalUuid(
        JsonNode p, String field
    ) {
        String value = text(p, field);

        return value == null
            ? null : UUID.fromString(value);
    }

    private BigDecimal decimal(
        JsonNode p, String field
    ) {
        String value = text(p, field);

        return value == null
            ? null : new BigDecimal(value);
    }
}
'@

# ==========================================
# 4. RabbitMQ Query Event Listener
# ==========================================

Write-Java "infrastructure/adapter/in/messaging/QueryEventListener.java" @'
package com.eventhub.query.infrastructure.adapter.in.messaging;

import com.eventhub.query.application.usecase.ProjectionService;

import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import tools.jackson.databind.json.JsonMapper;

@Component
public class QueryEventListener {

    private static final Logger log =
        LoggerFactory.getLogger(QueryEventListener.class);

    private final ProjectionService projections;

    private final JsonMapper mapper =
        JsonMapper.builder().build();

    public QueryEventListener(
        ProjectionService projections
    ) {
        this.projections = projections;
    }

    @RabbitListener(
        queues = "query.queue",
        autoStartup = "${query.consumer.enabled:false}"
    )
    public void receive(Message raw) {

        String key = raw.getMessageProperties()
            .getReceivedRoutingKey();

        var message = mapper.readTree(raw.getBody());

        projections.project(key, message);

        log.info(
            "Projection processed: routingKey={}",
            key
        );
    }
}
'@

Write-Host ""
Write-Host "========================================"
Write-Host "QUERY PROJECTIONS GENERATED SUCCESSFULLY" `
    -ForegroundColor Green
Write-Host "========================================"
