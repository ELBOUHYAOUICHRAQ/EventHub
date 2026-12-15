package com.eventhub.event.application.usecase;

import com.eventhub.event.application.port.out.*;
import com.eventhub.event.domain.model.Event;
import com.eventhub.event.domain.model.TicketType;

import org.springframework.stereotype.Component;

import java.time.Instant;
import java.util.UUID;

@Component
public class CatalogEventProducer {

    private final OutboxPort outbox;

    public CatalogEventProducer(OutboxPort outbox) {
        this.outbox = outbox;
    }

    public void publishEvent(Event event) {

        publish(
            event.id(),
            "EventSnapshot",
            "event.snapshot",
            event,
            event.updatedAt()
        );
    }

    public void publishTicket(TicketType ticket) {

        publish(
            ticket.id(),
            "TicketTypeSnapshot",
            "ticket-type.snapshot",
            ticket,
            ticket.updatedAt()
        );
    }

    private void publish(
        UUID aggregateId,
        String type,
        String key,
        Object payload,
        Instant occurredAt
    ) {

        var message = new MessageEnvelope<>(
            UUID.randomUUID(),
            aggregateId,
            null,
            type,
            1,
            occurredAt,
            payload
        );

        outbox.enqueue(
            aggregateId,
            "eventhub.events",
            key,
            message
        );
    }
}
