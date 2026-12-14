package com.eventhub.payment.domain.event;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

public final class PaymentEvents {

    private PaymentEvents() {}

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

    public record RefundSucceeded(
        UUID refundId,
        UUID paymentId,
        UUID orderId,
        BigDecimal amount,
        Instant occurredAt
    ) {}
}
