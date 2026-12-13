package com.eventhub.booking.application.usecase;

import com.eventhub.booking.application.port.out.*;
import com.eventhub.booking.application.port.out.ReservationMessages.*;
import com.eventhub.booking.domain.model.Order;

import org.springframework.stereotype.Component;

import java.time.Instant;
import java.util.UUID;

@Component
public class ReservationCommandProducer {

    private final OutboxPort outbox;

    public ReservationCommandProducer(OutboxPort outbox) {
        this.outbox = outbox;
    }

    public void send(Order order) {

        var item = order.getItems().get(0);

        var command = new ReserveSeats(
            order.getId(),
            order.getEventId(),
            item.ticketTypeId(),
            item.quantity()
        );

        var message = new MessageEnvelope<>(
            UUID.randomUUID(),
            order.getId(),
            null,
            "ReserveSeats",
            1,
            Instant.now(),
            command
        );

        outbox.enqueue(
            order.getId(),
            "eventhub.commands",
            "event.reserve-seats",
            message
        );
    }
}
