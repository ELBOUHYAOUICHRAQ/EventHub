package com.eventhub.booking.application.usecase;

import com.eventhub.booking.application.port.out.*;
import com.eventhub.booking.application.port.out.SagaMessages.*;
import com.eventhub.booking.domain.model.*;
import com.eventhub.booking.domain.exception.*;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@Service
@Transactional
public class SagaOrchestrator {

    private final OrderRepositoryPort orders;
    private final OutboxPort outbox;
    private final ProcessedMessagePort processed;

    public SagaOrchestrator(
        OrderRepositoryPort orders,
        OutboxPort outbox,
        ProcessedMessagePort processed
    ) {
        this.orders = orders;
        this.outbox = outbox;
        this.processed = processed;
    }

    public Order start(UUID orderId) {

        Order order = load(orderId);

        if (order.getStatus() == OrderStatus.PAYMENT_PENDING ||
            order.getStatus() == OrderStatus.PAYMENT_UNKNOWN ||
            order.getStatus() == OrderStatus.CONFIRMED) {
            return order;
        }

        if (order.getTotalAmount().signum() <= 0) {
            throw new DomainException(
                "Payment amount must be positive"
            );
        }

        order.startPayment(Instant.now());

        orders.save(order);

        reservationCommand(
            order,
            "StartReservationPayment",
            "event.start-payment",
            null
        );

        return order;
    }

    public void reservationStarted(
        MessageEnvelope<ReservationResult> message
    ) {

        if (!register(message)) {
            return;
        }

        Order order = load(message.payload().orderId());

        validateReservation(
            order, message.payload().reservationId()
        );

        if (order.getStatus() != OrderStatus.PAYMENT_PENDING ||
            order.getPaymentId() != null) {
            return;
        }

        var command = new ProcessPayment(
            order.getId(),
            order.getTotalAmount(),
            order.getCurrency(),
            "payment-" + order.getId()
        );

        send(
            order,
            "eventhub.commands",
            "payment.process",
            "ProcessPayment",
            command,
            message.messageId()
        );
    }

    public void paymentSucceeded(
        MessageEnvelope<PaymentSucceeded> message
    ) {

        if (!register(message)) {
            return;
        }

        var payload = message.payload();

        Order order = load(payload.orderId());

        if (order.getStatus() == OrderStatus.CONFIRMED) {
            return;
        }

        if (!awaitingPayment(order)) {
            throw new InvalidStateException(
                "Order is not awaiting payment"
            );
        }

        if (order.getTotalAmount().compareTo(
                payload.amount()) != 0 ||
            !order.getCurrency().equals(
                payload.currency()) ||
            payload.providerReference() == null ||
            payload.providerReference().isBlank()) {

            throw new DomainException(
                "Payment does not match order"
            );
        }

        order.paymentSucceeded(
            payload.paymentId(),
            Instant.now()
        );

        orders.save(order);

        reservationCommand(
            order,
            "ConfirmReservation",
            "event.confirm-reservation",
            message.messageId()
        );
    }

    public void paymentFailed(
        MessageEnvelope<PaymentFailed> message
    ) {

        if (!register(message)) {
            return;
        }

        Order order = load(message.payload().orderId());

        if (order.getStatus() == OrderStatus.FAILED) {
            return;
        }

        if (!awaitingPayment(order) ||
            order.getPaymentId() != null) {

            throw new InvalidStateException(
                "Order cannot compensate payment"
            );
        }

        reservationCommand(
            order,
            "ReleaseReservation",
            "event.release-reservation",
            message.messageId()
        );
    }

    public void paymentUnknown(
        MessageEnvelope<PaymentUnknown> message
    ) {

        if (!register(message)) {
            return;
        }

        Order order = load(message.payload().orderId());

        if (order.getStatus() == OrderStatus.PAYMENT_PENDING &&
            order.getPaymentId() == null) {

            order.markPaymentUnknown(Instant.now());

            orders.save(order);
        }
    }

    public void reservationConfirmed(
        MessageEnvelope<ReservationResult> message
    ) {

        if (!register(message)) {
            return;
        }

        Order order = load(message.payload().orderId());

        validateReservation(
            order, message.payload().reservationId()
        );

        if (order.getStatus() == OrderStatus.CONFIRMED) {
            return;
        }

        order.confirm(true, Instant.now());

        orders.save(order);

        publishOrder(
            order,
            "OrderConfirmed",
            "order.confirmed",
            message.messageId()
        );
    }

    public void reservationReleased(
        MessageEnvelope<ReservationResult> message
    ) {

        if (!register(message)) {
            return;
        }

        Order order = load(message.payload().orderId());

        validateReservation(
            order, message.payload().reservationId()
        );

        if (order.getStatus() == OrderStatus.FAILED) {
            return;
        }

        if (!awaitingPayment(order) ||
            order.getPaymentId() != null) {
            throw new InvalidStateException(
                "Unexpected reservation release"
            );
        }

        order.fail(
            "Payment failed or reservation unavailable",
            true,
            Instant.now()
        );

        orders.save(order);

        publishOrder(
            order,
            "OrderFailed",
            "order.failed",
            message.messageId()
        );
    }

    private boolean awaitingPayment(Order order) {

        return order.getStatus() == OrderStatus.PAYMENT_PENDING ||
               order.getStatus() == OrderStatus.PAYMENT_UNKNOWN;
    }

    private boolean register(MessageEnvelope<?> message) {

        return processed.register(
            message.messageId(),
            "booking-saga"
        );
    }

    private Order load(UUID id) {

        return orders.findById(id)
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Order not found: " + id
                )
            );
    }

    private UUID reservationId(Order order) {

        if (order.getItems().size() != 1) {
            throw new DomainException(
                "Only one ticket type is supported"
            );
        }

        UUID id = order.getItems().get(0).reservationId();

        if (id == null) {
            throw new DomainException(
                "Reservation not available"
            );
        }

        return id;
    }

    private void validateReservation(
        Order order,
        UUID reservationId
    ) {

        if (!reservationId(order).equals(reservationId)) {
            throw new DomainException(
                "Reservation does not match order"
            );
        }
    }

    private void reservationCommand(
        Order order,
        String type,
        String routingKey,
        UUID causationId
    ) {

        send(
            order,
            "eventhub.commands",
            routingKey,
            type,
            new ReservationCommand(
                order.getId(),
                reservationId(order)
            ),
            causationId
        );
    }

    private void publishOrder(
        Order order,
        String type,
        String routingKey,
        UUID causationId
    ) {

        send(
            order,
            "eventhub.events",
            routingKey,
            type,
            new OrderResult(
                order.getId(),
                order.getEventId(),
                order.getAttendeeId(),
                order.getTotalAmount(),
                order.getCurrency(),
                order.getStatus().name()
            ),
            causationId
        );
    }

    private void send(
        Order order,
        String exchange,
        String routingKey,
        String type,
        Object payload,
        UUID causationId
    ) {

        outbox.enqueue(
            order.getId(),
            exchange,
            routingKey,
            new MessageEnvelope<>(
                UUID.randomUUID(),
                order.getId(),
                causationId,
                type,
                1,
                Instant.now(),
                payload
            )
        );
    }
}