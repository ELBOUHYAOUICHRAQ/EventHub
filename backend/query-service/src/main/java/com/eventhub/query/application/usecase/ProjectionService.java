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
    private final CatalogProjectionPort catalog;

    public ProjectionService(
        ProjectionPort projections,
        ProcessedMessagePort processed,
        CatalogProjectionPort catalog
    ) {
        this.projections = projections;
        this.processed = processed;
        this.catalog = catalog;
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

            case "event.snapshot" ->
                catalog.updateEvent(payload, occurredAt);

            case "ticket-type.snapshot" ->
                catalog.updateTicket(payload, occurredAt);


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

