package com.eventhub.payment.domain.model;

import com.eventhub.payment.domain.exception.PaymentException;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

public record Refund(
    UUID id,
    UUID paymentId,
    UUID orderId,
    BigDecimal amount,
    String idempotencyKey,
    RefundStatus status,
    String providerReference,
    String reason,
    long version,
    Instant createdAt,
    Instant updatedAt
) {

    public static Refund create(
        Payment payment,
        String idempotencyKey,
        String reason
    ) {

        if (payment.status() != PaymentStatus.SUCCEEDED) {
            throw new PaymentException(
                "Only successful payments can be refunded"
            );
        }

        if (idempotencyKey == null ||
            idempotencyKey.isBlank()) {

            throw new PaymentException(
                "Refund idempotency key is required"
            );
        }

        Instant now = Instant.now();

        return new Refund(
            UUID.randomUUID(),
            payment.id(),
            payment.orderId(),
            payment.amount(),
            idempotencyKey,
            RefundStatus.PENDING,
            null,
            reason,
            0,
            now,
            now
        );
    }

    public Refund startProcessing() {

        if (status != RefundStatus.PENDING) {
            throw new PaymentException(
                "Refund is not pending"
            );
        }

        return transition(
            RefundStatus.PROCESSING,
            providerReference
        );
    }

    public Refund succeed(String reference) {

        if (reference == null || reference.isBlank()) {
            throw new PaymentException(
                "Refund reference is required"
            );
        }

        if (status == RefundStatus.SUCCEEDED &&
            reference.equals(providerReference)) {
            return this;
        }

        requireProcessingState();

        return transition(
            RefundStatus.SUCCEEDED,
            reference
        );
    }

    public Refund fail() {

        if (status == RefundStatus.FAILED) {
            return this;
        }

        requireProcessingState();

        return transition(
            RefundStatus.FAILED,
            providerReference
        );
    }

    public Refund markUnknown() {

        if (status == RefundStatus.UNKNOWN) {
            return this;
        }

        requireProcessingState();

        return transition(
            RefundStatus.UNKNOWN,
            providerReference
        );
    }

    private void requireProcessingState() {

        if (status != RefundStatus.PROCESSING &&
            status != RefundStatus.UNKNOWN) {

            throw new PaymentException(
                "Invalid refund state"
            );
        }
    }

    private Refund transition(
        RefundStatus newStatus,
        String reference
    ) {

        return new Refund(
            id,
            paymentId,
            orderId,
            amount,
            idempotencyKey,
            newStatus,
            reference,
            reason,
            version + 1,
            createdAt,
            Instant.now()
        );
    }
}
