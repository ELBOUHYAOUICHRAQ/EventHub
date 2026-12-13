package com.eventhub.booking.application.port.in;

import com.eventhub.booking.domain.model.Order;
import com.eventhub.booking.domain.event.DomainEvent;

import java.util.List;
import java.util.UUID;

public interface BookingUseCase {

    Order create(CreateOrderCommand command);

    Order get(UUID id);

    List<DomainEvent> history(UUID id);
}
