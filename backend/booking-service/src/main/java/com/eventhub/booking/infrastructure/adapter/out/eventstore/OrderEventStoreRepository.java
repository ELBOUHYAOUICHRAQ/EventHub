package com.eventhub.booking.infrastructure.adapter.out.eventstore;

import com.eventhub.booking.application.port.out.*;
import com.eventhub.booking.domain.model.Order;

import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public class OrderEventStoreRepository
        implements OrderRepositoryPort {

    private final EventStorePort eventStore;

    public OrderEventStoreRepository(
        EventStorePort eventStore
    ) {
        this.eventStore = eventStore;
    }

    @Override
    public void save(Order order) {

        var events = order.pendingEvents();

        long expectedVersion =
            order.getVersion() - events.size();

        eventStore.append(
            order.getId(),
            "ORDER",
            expectedVersion,
            events
        );

        order.markEventsCommitted();
    }

    @Override
    public Optional<Order> findById(UUID id) {

        var history = eventStore.load(id, "ORDER");

        if (history.isEmpty()) {
            return Optional.empty();
        }

        return Optional.of(Order.replay(history));
    }
}
