package com.eventhub.booking.domain.event;

import com.eventhub.booking.domain.model.OrderItem;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class OrderEvents {

    private OrderEvents() {}

    public record OrderCreated(
        UUID aggregateId,
        UUID attendeeId,
        UUID eventId,
        List<OrderItem> items,
        Instant occurredAt
    ) implements DomainEvent {

        public OrderCreated {
            items = List.copyOf(items);
        }
    }

    public record SeatsReserved(
        UUID aggregateId,
        List<OrderItem> items,
        Instant expiresAt,
        Instant occurredAt
    ) implements DomainEvent {

        public SeatsReserved {
            items = List.copyOf(items);
        }
    }

    public record OrderPaymentStarted(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record PaymentOutcomeUnknown(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record PaymentSucceeded(
        UUID aggregateId,
        UUID paymentId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record OrderConfirmed(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record OrderFailed(
        UUID aggregateId,
        String reason,
        Instant occurredAt
    ) implements DomainEvent {}

    public record OrderExpired(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record CancellationRequested(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record OrderCancelled(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record RefundRequested(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record OrderRefunded(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}
}
