package com.eventhub.event.application.port.out;

import com.eventhub.event.domain.model.Event;

import java.util.UUID;
import java.util.List;
import java.util.Optional;

public interface EventRepositoryPort {

    Event save(Event domain);

    Optional<Event> findById(UUID id);

    List<Event> findAll();

    Optional<Event> findByIdForUpdate(UUID id);
}
