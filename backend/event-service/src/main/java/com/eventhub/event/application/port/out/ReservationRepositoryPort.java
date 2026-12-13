package com.eventhub.event.application.port.out;

import com.eventhub.event.domain.model.Reservation;

import java.util.UUID;
import java.util.List;
import java.util.Optional;

public interface ReservationRepositoryPort {

    Reservation save(Reservation domain);

    Optional<Reservation> findById(UUID id);

    List<Reservation> findAll();

    Optional<Reservation> findByIdForUpdate(UUID id);
}
