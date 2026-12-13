package com.eventhub.booking.domain.event;

import java.time.Instant;
import java.util.UUID;

public interface DomainEvent {

    UUID aggregateId();

    Instant occurredAt();

    default String eventType() {
        return getClass().getSimpleName();
    }
}
