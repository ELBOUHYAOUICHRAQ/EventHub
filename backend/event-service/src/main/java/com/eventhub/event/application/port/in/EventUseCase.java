package com.eventhub.event.application.port.in;

import com.eventhub.event.domain.model.Event;
import com.eventhub.event.domain.model.TicketType;

import java.util.List;
import java.util.UUID;

public interface EventUseCase {

    Event create(EventCommand command);

    Event update(UUID id, EventCommand command);

    Event getPublishedEvent(UUID id);

    List<Event> findPublished();

    Event submit(UUID id);

    Event approve(UUID id);

    Event publish(UUID id);

    Event suspend(UUID id);

    Event resume(UUID id);

    Event cancel(UUID id);

    TicketType createTicketType(
        UUID eventId,
        TicketTypeCommand command
    );

    List<TicketType> findTicketTypes(UUID eventId);
}
