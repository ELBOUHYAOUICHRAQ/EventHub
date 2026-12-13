package com.eventhub.event.domain.model;

import com.eventhub.event.domain.exception.DomainException;
import com.eventhub.event.domain.exception.InvalidStateException;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.Duration;
import java.util.Objects;
import java.util.UUID;

public record Reservation(
        UUID id,
        UUID orderId,
        UUID ticketTypeId,
        int quantity,
        BigDecimal unitPrice,
        String currency,
        ReservationStatus status,
        Instant expiresAt,
        Instant paymentStartedAt,
        long version,
        Instant createdAt,
        Instant updatedAt
) {

    public static final Duration HOLD_DURATION =
            Duration.ofMinutes(10);

    public Reservation {

        Objects.requireNonNull(id);
        Objects.requireNonNull(orderId);
        Objects.requireNonNull(ticketTypeId);
        Objects.requireNonNull(unitPrice);
        Objects.requireNonNull(status);
        Objects.requireNonNull(expiresAt);
        Objects.requireNonNull(createdAt);
        Objects.requireNonNull(updatedAt);

        if (quantity <= 0) {
            throw new DomainException(
                "Quantity must be positive"
            );
        }

        if (unitPrice.signum() < 0) {
            throw new DomainException(
                "Unit price cannot be negative"
            );
        }

        unitPrice = unitPrice.setScale(
            2, RoundingMode.UNNECESSARY
        );

        if (unitPrice.precision() > 12) {
            throw new DomainException(
                "Unit price exceeds supported precision"
            );
        }

        if (!"MAD".equals(currency)) {
            throw new DomainException(
                "Only MAD currency is supported"
            );
        }

        if (!expiresAt.isAfter(createdAt)) {
            throw new DomainException(
                "Invalid expiration date"
            );
        }

        if (version < 0) {
            throw new DomainException("Invalid version");
        }

        if ((status == ReservationStatus.PAYMENT_PENDING
                || status == ReservationStatus.CONFIRMED)
                && paymentStartedAt == null) {
            throw new DomainException(
                "Payment start timestamp is required"
            );
        }
    }

    public static Reservation hold(
            UUID orderId,
            UUID ticketTypeId,
            int quantity,
            BigDecimal unitPrice,
            Instant now
    ) {
        return new Reservation(
            UUID.randomUUID(),
            orderId,
            ticketTypeId,
            quantity,
            unitPrice,
            "MAD",
            ReservationStatus.HELD,
            now.plus(HOLD_DURATION),
            null,
            0,
            now,
            now
        );
    }

    public Reservation startPayment(Instant now) {

        if (status == ReservationStatus.PAYMENT_PENDING) {
            return this;
        }

        requireStatus(ReservationStatus.HELD);

        if (hasReachedDeadline(now)) {
            throw new InvalidStateException(
                "Reservation has expired"
            );
        }

        return transition(
            ReservationStatus.PAYMENT_PENDING,
            now,
            now
        );
    }

    public Reservation confirm(Instant now) {

        if (status == ReservationStatus.CONFIRMED) {
            return this;
        }

        requireStatus(ReservationStatus.PAYMENT_PENDING);

        return transition(
            ReservationStatus.CONFIRMED,
            paymentStartedAt,
            now
        );
    }

    public Reservation expire(Instant now) {

        if (status == ReservationStatus.EXPIRED) {
            return this;
        }

        requireStatus(ReservationStatus.HELD);

        if (!hasReachedDeadline(now)) {
            throw new InvalidStateException(
                "Reservation is not expired yet"
            );
        }

        return transition(
            ReservationStatus.EXPIRED,
            null,
            now
        );
    }

    public Reservation release(
            boolean safeCompensation,
            Instant now
    ) {

        if (status == ReservationStatus.RELEASED
                || status == ReservationStatus.EXPIRED) {
            return this;
        }

        if (status == ReservationStatus.PAYMENT_PENDING
                && !safeCompensation) {
            throw new InvalidStateException(
                "Payment outcome must be reconciled"
            );
        }

        if (status != ReservationStatus.HELD
                && status != ReservationStatus.PAYMENT_PENDING) {
            throw new InvalidStateException(
                "Reservation cannot be released"
            );
        }

        return transition(
            ReservationStatus.RELEASED,
            paymentStartedAt,
            now
        );
    }

    public boolean hasReachedDeadline(Instant now) {
        return !now.isBefore(expiresAt);
    }

    public boolean canExpire(Instant now) {
        return status == ReservationStatus.HELD
                && hasReachedDeadline(now);
    }

    public BigDecimal totalAmount() {
        return unitPrice.multiply(
            BigDecimal.valueOf(quantity)
        );
    }

    private Reservation transition(
            ReservationStatus newStatus,
            Instant paymentStart,
            Instant now
    ) {
        return new Reservation(
            id, orderId, ticketTypeId,
            quantity, unitPrice, currency,
            newStatus, expiresAt, paymentStart,
            version + 1, createdAt, now
        );
    }

    private void requireStatus(
            ReservationStatus expected
    ) {
        if (status != expected) {
            throw new InvalidStateException(
                "Expected " + expected + " but was " + status
            );
        }
    }
}
