package com.eventhub.booking.domain.model;

import com.eventhub.booking.domain.event.DomainEvent;
import com.eventhub.booking.domain.event.OrderEvents.*;
import com.eventhub.booking.domain.exception.*;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.*;

public class Order {

    private UUID id;
    private UUID attendeeId;
    private UUID eventId;

    private List<OrderItem> items = List.of();

    private BigDecimal totalAmount = BigDecimal.ZERO;
    private String currency = "MAD";

    private OrderStatus status;
    private UUID paymentId;

    private Instant reservationExpiresAt;
    private Instant createdAt;

    private long version;

    private final List<DomainEvent> pendingEvents =
        new ArrayList<>();

    private Order() {}

    public static Order create(
        UUID attendeeId,
        UUID eventId,
        List<OrderItem> items,
        Instant now
    ) {

        Objects.requireNonNull(attendeeId);
        Objects.requireNonNull(eventId);

        if (items == null || items.isEmpty()) {
            throw new DomainException(
                "Order must contain at least one item"
            );
        }

        Set<UUID> ticketTypes = new HashSet<>();

        for (OrderItem item : items) {

            if (!ticketTypes.add(item.ticketTypeId())) {
                throw new DomainException(
                    "Duplicate ticket type"
                );
            }

            if (item.reservationId() != null ||
                item.unitPrice() != null) {

                throw new DomainException(
                    "Reservation and price must come from Event Service"
                );
            }
        }

        Order order = new Order();

        order.raise(new OrderCreated(
            UUID.randomUUID(),
            attendeeId,
            eventId,
            items,
            now
        ));

        return order;
    }

    public void reserve(
        List<OrderItem> acceptedItems,
        Instant expiresAt,
        Instant now
    ) {

        requireStatus(OrderStatus.PENDING);

        if (acceptedItems == null ||
            acceptedItems.size() != items.size() ||
            expiresAt == null ||
            !expiresAt.isAfter(now)) {

            throw new DomainException(
                "Invalid reservation response"
            );
        }

        Map<UUID, Integer> requested = new HashMap<>();

        for (OrderItem item : items) {
            requested.put(
                item.ticketTypeId(),
                item.quantity()
            );
        }

        Set<UUID> seen = new HashSet<>();

        for (OrderItem item : acceptedItems) {

            if (!seen.add(item.ticketTypeId()) ||
                !Objects.equals(
                    requested.get(item.ticketTypeId()),
                    item.quantity()
                ) ||
                item.reservationId() == null ||
                item.unitPrice() == null) {

                throw new DomainException(
                    "Reservation does not match order"
                );
            }
        }

        raise(new SeatsReserved(
            id, acceptedItems, expiresAt, now
        ));
    }

    public void startPayment(Instant now) {

        requireStatus(OrderStatus.RESERVED);

        if (!now.isBefore(reservationExpiresAt)) {
            throw new InvalidStateException(
                "Reservation has expired"
            );
        }

        raise(new OrderPaymentStarted(id, now));
    }

    public void markPaymentUnknown(Instant now) {

        requireStatus(OrderStatus.PAYMENT_PENDING);

        if (paymentId != null) {
            throw new InvalidStateException(
                "Payment already succeeded"
            );
        }

        raise(new PaymentOutcomeUnknown(id, now));
    }

    public void paymentSucceeded(
        UUID paymentId,
        Instant now
    ) {

        Objects.requireNonNull(paymentId);

        if (this.paymentId != null) {

            if (this.paymentId.equals(paymentId)) {
                return;
            }

            throw new InvalidStateException(
                "Conflicting payment identifier"
            );
        }

        requirePaymentState();

        raise(new PaymentSucceeded(
            id, paymentId, now
        ));
    }

    public void confirm(
        boolean inventoryConfirmed,
        Instant now
    ) {

        if (status == OrderStatus.CONFIRMED) {
            return;
        }

        requirePaymentState();

        if (paymentId == null || !inventoryConfirmed) {
            throw new InvalidStateException(
                "Payment and inventory must be confirmed"
            );
        }

        raise(new OrderConfirmed(id, now));
    }

    public void fail(
        String reason,
        boolean safeCompensation,
        Instant now
    ) {

        if (status == OrderStatus.FAILED) {
            return;
        }

        if (status != OrderStatus.PENDING &&
            status != OrderStatus.RESERVED &&
            status != OrderStatus.PAYMENT_PENDING &&
            status != OrderStatus.PAYMENT_UNKNOWN) {

            throw new InvalidStateException(
                "Order cannot fail in current state"
            );
        }

        if (paymentId != null ||
            (status != OrderStatus.PENDING &&
             !safeCompensation)) {

            throw new InvalidStateException(
                "Compensation must be verified"
            );
        }

        raise(new OrderFailed(id, reason, now));
    }

    public void expire(Instant now) {

        requireStatus(OrderStatus.RESERVED);

        if (now.isBefore(reservationExpiresAt)) {
            throw new InvalidStateException(
                "Order has not expired"
            );
        }

        raise(new OrderExpired(id, now));
    }

    public void requestCancellation(Instant now) {

        requireStatus(OrderStatus.CONFIRMED);

        raise(new CancellationRequested(id, now));
    }

    public void cancel(
        boolean cancellationConfirmed,
        Instant now
    ) {

        requireStatus(OrderStatus.CANCELLATION_PENDING);

        if (!cancellationConfirmed) {
            throw new InvalidStateException(
                "Cancellation must be confirmed"
            );
        }

        raise(new OrderCancelled(id, now));
    }

    public void requestRefund(Instant now) {

        requireStatus(OrderStatus.CANCELLED);

        raise(new RefundRequested(id, now));
    }

    public void refund(Instant now) {

        requireStatus(OrderStatus.REFUND_PENDING);

        raise(new OrderRefunded(id, now));
    }

    private void raise(DomainEvent event) {

        apply(event);

        pendingEvents.add(event);
    }

    private void apply(DomainEvent event) {

        if (event instanceof OrderCreated e) {

            if (id != null) {
                throw new DomainException(
                    "Order already initialized"
                );
            }

            id = e.aggregateId();
            attendeeId = e.attendeeId();
            eventId = e.eventId();
            items = List.copyOf(e.items());
            createdAt = e.occurredAt();
            status = OrderStatus.PENDING;

        } else {

            if (!Objects.equals(id, event.aggregateId())) {
                throw new DomainException(
                    "Invalid aggregate identifier"
                );
            }

            if (event instanceof SeatsReserved e) {

                items = List.copyOf(e.items());

                totalAmount = items.stream()
                    .map(OrderItem::totalAmount)
                    .reduce(
                        BigDecimal.ZERO,
                        BigDecimal::add
                    );

                reservationExpiresAt = e.expiresAt();
                status = OrderStatus.RESERVED;

            } else if (event instanceof OrderPaymentStarted) {

                status = OrderStatus.PAYMENT_PENDING;

            } else if (event instanceof PaymentOutcomeUnknown) {

                status = OrderStatus.PAYMENT_UNKNOWN;

            } else if (event instanceof PaymentSucceeded e) {

                paymentId = e.paymentId();

            } else if (event instanceof OrderConfirmed) {

                status = OrderStatus.CONFIRMED;

            } else if (event instanceof OrderFailed) {

                status = OrderStatus.FAILED;

            } else if (event instanceof OrderExpired) {

                status = OrderStatus.EXPIRED;

            } else if (event instanceof CancellationRequested) {

                status = OrderStatus.CANCELLATION_PENDING;

            } else if (event instanceof OrderCancelled) {

                status = OrderStatus.CANCELLED;

            } else if (event instanceof RefundRequested) {

                status = OrderStatus.REFUND_PENDING;

            } else if (event instanceof OrderRefunded) {

                status = OrderStatus.REFUNDED;

            } else {
                throw new DomainException(
                    "Unsupported event type"
                );
            }
        }

        version++;
    }

    public static Order replay(
        List<DomainEvent> history
    ) {

        if (history == null || history.isEmpty()) {
            throw new DomainException(
                "Order history is empty"
            );
        }

        Order order = new Order();

        for (DomainEvent event : history) {
            order.apply(event);
        }

        return order;
    }

    private void requireStatus(OrderStatus expected) {

        if (status != expected) {
            throw new InvalidStateException(
                "Expected " + expected + " but was " + status
            );
        }
    }

    private void requirePaymentState() {

        if (status != OrderStatus.PAYMENT_PENDING &&
            status != OrderStatus.PAYMENT_UNKNOWN) {

            throw new InvalidStateException(
                "Order is not awaiting payment"
            );
        }
    }

    public List<DomainEvent> pendingEvents() {
        return List.copyOf(pendingEvents);
    }

    public void markEventsCommitted() {
        pendingEvents.clear();
    }

    public UUID getId() { return id; }
    public UUID getAttendeeId() { return attendeeId; }
    public UUID getEventId() { return eventId; }
    public List<OrderItem> getItems() { return items; }
    public BigDecimal getTotalAmount() { return totalAmount; }
    public String getCurrency() { return currency; }
    public OrderStatus getStatus() { return status; }
    public UUID getPaymentId() { return paymentId; }
    public Instant getReservationExpiresAt() {
        return reservationExpiresAt;
    }
    public Instant getCreatedAt() { return createdAt; }
    public long getVersion() { return version; }
}
