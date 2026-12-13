package com.eventhub.booking.application.port.out;

import com.eventhub.booking.domain.model.Ticket;

import java.util.Optional;
import java.util.UUID;

public interface TicketRepositoryPort {

    void save(Ticket ticket);

    Optional<Ticket> findById(UUID id);
}
