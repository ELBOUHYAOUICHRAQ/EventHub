package com.eventhub.booking.infrastructure.adapter.out.eventstore;

import com.eventhub.booking.application.port.out.*;
import com.eventhub.booking.domain.model.Ticket;

import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public class TicketEventStoreRepository
        implements TicketRepositoryPort {

    private final EventStorePort eventStore;

    public TicketEventStoreRepository(
        EventStorePort eventStore
    ) {
        this.eventStore = eventStore;
    }

    @Override
    public void save(Ticket ticket) {

        var events = ticket.pendingEvents();

        long expectedVersion =
            ticket.getVersion() - events.size();

        eventStore.append(
            ticket.getId(),
            "TICKET",
            expectedVersion,
            events
        );

        ticket.markEventsCommitted();
    }

    @Override
    public Optional<Ticket> findById(UUID id) {

        var history = eventStore.load(id, "TICKET");

        if (history.isEmpty()) {
            return Optional.empty();
        }

        return Optional.of(Ticket.replay(history));
    }
}
