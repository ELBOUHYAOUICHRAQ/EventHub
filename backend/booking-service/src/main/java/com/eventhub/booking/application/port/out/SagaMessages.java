package com.eventhub.booking.application.port.out;

import java.util.UUID;
import java.math.BigDecimal;
import java.time.Instant;

public final class SagaMessages {

    private SagaMessages() {}

    public record ReservationCommand(
        UUID orderId,
        UUID reservationId
    ) {}

    public record ReservationResult(
        UUID orderId,
        UUID reservationId
    ) {}

    public record ProcessPayment(
        UUID orderId,
        BigDecimal amount,
        String currency,
        String idempotencyKey
    ) {}

    public record PaymentSucceeded(
        UUID paymentId,
        UUID orderId,
        BigDecimal amount,
        String currency,
        String providerReference,
        Instant occurredAt
    ) {}

    public record PaymentFailed(
        UUID paymentId,
        UUID orderId,
        String reason,
        Instant occurredAt
    ) {}

    public record PaymentUnknown(
        UUID paymentId,
        UUID orderId,
        String reason,
        Instant occurredAt
    ) {}

    public record OrderResult(
        UUID orderId,
        UUID eventId,
        UUID attendeeId,
        BigDecimal amount,
        String currency,
        String status
    ) {}
}