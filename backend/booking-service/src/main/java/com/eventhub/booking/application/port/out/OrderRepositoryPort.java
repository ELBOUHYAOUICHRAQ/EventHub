package com.eventhub.booking.application.port.out;

import com.eventhub.booking.domain.model.Order;

import java.util.Optional;
import java.util.UUID;

public interface OrderRepositoryPort {

    void save(Order order);

    Optional<Order> findById(UUID id);
}
