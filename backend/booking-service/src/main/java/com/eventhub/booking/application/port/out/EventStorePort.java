package com.eventhub.booking.application.port.out;

import com.eventhub.booking.domain.event.DomainEvent;

import java.util.List;
import java.util.UUID;

public interface EventStorePort {

    List<DomainEvent> load(
        UUID aggregateId,
        String aggregateType
    );

    void append(
        UUID aggregateId,
        String aggregateType,
        long expectedVersion,
        List<DomainEvent> events
    );
}
