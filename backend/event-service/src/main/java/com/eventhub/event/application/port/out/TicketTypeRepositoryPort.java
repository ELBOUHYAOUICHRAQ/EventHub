package com.eventhub.event.application.port.out;

import com.eventhub.event.domain.model.TicketType;

import java.util.UUID;
import java.util.List;
import java.util.Optional;

public interface TicketTypeRepositoryPort {

    TicketType save(TicketType domain);

    Optional<TicketType> findById(UUID id);

    List<TicketType> findAll();

    Optional<TicketType> findByIdForUpdate(UUID id);
}
