package com.eventhub.booking.application.usecase;

import com.eventhub.booking.application.port.out.*;
import com.eventhub.booking.application.port.out.ReservationMessages.*;
import com.eventhub.booking.domain.model.*;
import com.eventhub.booking.domain.exception.*;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;

@Service
public class ReservationResultHandler {

    private final OrderRepositoryPort orders;
    private final ProcessedMessagePort processed;

    public ReservationResultHandler(
        OrderRepositoryPort orders,
        ProcessedMessagePort processed
    ) {
        this.orders = orders;
        this.processed = processed;
    }

    @Transactional
    public void held(
        MessageEnvelope<ReservationHeld> message
    ) {

        if (!processed.register(
                message.messageId(),
                "reservation-result")) {
            return;
        }

        var payload = message.payload();

        Order order = orders.findById(payload.orderId())
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Order not found"
                )
            );

        if (order.getStatus() != OrderStatus.PENDING) {
            return;
        }

        var item = new OrderItem(
            payload.ticketTypeId(),
            payload.reservationId(),
            payload.quantity(),
            payload.unitPrice()
        );

        order.reserve(
            List.of(item),
            payload.expiresAt(),
            Instant.now()
        );

        orders.save(order);
    }

    @Transactional
    public void rejected(
        MessageEnvelope<ReservationRejected> message
    ) {

        if (!processed.register(
                message.messageId(),
                "reservation-result")) {
            return;
        }

        var payload = message.payload();

        Order order = orders.findById(payload.orderId())
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Order not found"
                )
            );

        if (order.getStatus() != OrderStatus.PENDING) {
            return;
        }

        order.fail(
            payload.reason(),
            true,
            Instant.now()
        );

        orders.save(order);
    }
}
