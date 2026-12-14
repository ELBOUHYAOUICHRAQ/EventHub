package com.eventhub.payment.domain.model;

import com.eventhub.payment.domain.exception.PaymentException;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.Objects;
import java.util.UUID;

public record Payment(
    UUID id,
    UUID orderId,
    BigDecimal amount,
    String currency,
    String idempotencyKey,
    PaymentStatus status,
    String providerReference,
    String failureReason,
    long version,
    Instant createdAt,
    Instant updatedAt
) {

    public static Payment create(
        UUID orderId,
        BigDecimal amount,
        String currency,
        String idempotencyKey
    ) {

        Objects.requireNonNull(orderId);

        if (amount == null || amount.signum() <= 0) {
            throw new PaymentException(
                "Payment amount must be positive"
            );
        }

        if (!"MAD".equals(currency)) {
            throw new PaymentException(
                "Unsupported currency"
            );
        }

        if (idempotencyKey == null ||
            idempotencyKey.isBlank()) {

            throw new PaymentException(
                "Idempotency key is required"
            );
        }

        Instant now = Instant.now();

        return new Payment(
            UUID.randomUUID(),
            orderId,
            amount,
            currency,
            idempotencyKey,
            PaymentStatus.PENDING,
            null,
            null,
            0,
            now,
            now
        );
    }

    public Payment startProcessing() {

        if (status == PaymentStatus.PROCESSING) {
            return this;
        }

        requireStatus(PaymentStatus.PENDING);

        return transition(
            PaymentStatus.PROCESSING,
            providerReference,
            null
        );
    }

    public Payment succeed(String reference) {

        if (reference == null || reference.isBlank()) {
            throw new PaymentException(
                "Provider reference is required"
            );
        }

        if (status == PaymentStatus.SUCCEEDED) {

            if (Objects.equals(providerReference, reference)) {
                return this;
            }

            throw new PaymentException(
                "Conflicting provider reference"
            );
        }

        requireProcessingState();

        return transition(
            PaymentStatus.SUCCEEDED,
            reference,
            null
        );
    }

    public Payment fail(String reason) {

        if (status == PaymentStatus.FAILED) {
            return this;
        }

        requireProcessingState();

        return transition(
            PaymentStatus.FAILED,
            providerReference,
            reason
        );
    }

    public Payment markUnknown(String reason) {

        if (status == PaymentStatus.UNKNOWN) {
            return this;
        }

        requireStatus(PaymentStatus.PROCESSING);

        return transition(
            PaymentStatus.UNKNOWN,
            providerReference,
            reason
        );
    }

    public Payment markRefunded() {

        if (status == PaymentStatus.REFUNDED) {
            return this;
        }

        requireStatus(PaymentStatus.SUCCEEDED);

        return transition(
            PaymentStatus.REFUNDED,
            providerReference,
            null
        );
    }

    private Payment transition(
        PaymentStatus newStatus,
        String reference,
        String reason
    ) {

        return new Payment(
            id,
            orderId,
            amount,
            currency,
            idempotencyKey,
            newStatus,
            reference,
            reason,
            version + 1,
            createdAt,
            Instant.now()
        );
    }

    private void requireStatus(PaymentStatus expected) {

        if (status != expected) {
            throw new PaymentException(
                "Expected " + expected + " but was " + status
            );
        }
    }

    private void requireProcessingState() {

        if (status != PaymentStatus.PROCESSING &&
            status != PaymentStatus.UNKNOWN) {

            throw new PaymentException(
                "Payment is not awaiting a provider result"
            );
        }
    }
}
