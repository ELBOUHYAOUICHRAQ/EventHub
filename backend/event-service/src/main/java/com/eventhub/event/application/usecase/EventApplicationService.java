package com.eventhub.event.application.usecase;

import com.eventhub.event.application.port.in.*;
import com.eventhub.event.application.port.out.*;
import com.eventhub.event.domain.model.*;
import com.eventhub.event.domain.exception.*;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.Objects;
import java.util.function.UnaryOperator;

@Service
@Transactional
public class EventApplicationService implements EventUseCase {

    private final EventRepositoryPort events;
    private final TicketTypeRepositoryPort ticketTypes;
    private final CatalogEventProducer catalog;

    public EventApplicationService(
        EventRepositoryPort events,
        TicketTypeRepositoryPort ticketTypes,
        CatalogEventProducer catalog
    ) {
        this.events = events;
        this.ticketTypes = ticketTypes;
        this.catalog = catalog;
    }

    @Override
    public Event create(EventCommand command) {

        Event event = Event.create(
            command.organizerId(),
            command.title(),
            command.description(),
            command.city(),
            command.venue(),
            command.category(),
            command.startDate(),
            command.endDate(),
            Instant.now()
        );

        return saveAndPublish(event);
    }

    @Override
    public Event update(UUID id, EventCommand command) {

        Event current = getForUpdate(id);

        if (!Objects.equals(
                current.organizerId(),
                command.organizerId())) {
            throw new DomainException("Organizer mismatch");
        }

        if (current.status() != EventStatus.DRAFT) {
            throw new InvalidStateException(
                "Only draft events can be edited"
            );
        }

        Instant now = Instant.now();

        if (command.startDate() == null
                || !command.startDate().isAfter(now)) {
            throw new DomainException(
                "Event must start in the future"
            );
        }

        Event updated = new Event(
            current.id(),
            current.organizerId(),
            command.title(),
            command.description(),
            command.city(),
            command.venue(),
            command.category(),
            command.startDate(),
            command.endDate(),
            current.status(),
            current.version() + 1,
            current.createdAt(),
            now
        );

        return saveAndPublish(updated);
    }

    @Override
    @Transactional(readOnly = true)
    public Event getPublishedEvent(UUID id) {

        Event event = events.findById(id)
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Event not found: " + id
                )
            );

        if (event.status() != EventStatus.PUBLISHED) {
            throw new ResourceNotFoundException(
                "Published event not found"
            );
        }

        return event;
    }

    @Override
    @Transactional(readOnly = true)
    public List<Event> findPublished() {

        return events.findAll()
            .stream()
            .filter(e -> e.status() == EventStatus.PUBLISHED)
            .toList();
    }

    @Override
    public Event submit(UUID id) {
        return change(id, e -> e.submit(Instant.now()));
    }

    @Override
    public Event approve(UUID id) {
        return change(id, e -> e.approve(Instant.now()));
    }

    @Override
    public Event publish(UUID id) {

        Event event = getForUpdate(id);

        boolean hasTicketTypes = ticketTypes.findAll()
            .stream()
            .anyMatch(t -> t.eventId().equals(id));

        return saveAndPublish(
            event.publish(hasTicketTypes, Instant.now())
        );
    }

    @Override
    public Event suspend(UUID id) {
        return change(id, e -> e.suspend(Instant.now()));
    }

    @Override
    public Event resume(UUID id) {
        return change(id, e -> e.resume(Instant.now()));
    }

    @Override
    public Event cancel(UUID id) {
        return change(id, e -> e.cancel(Instant.now()));
    }

    @Override
    public TicketType createTicketType(
        UUID eventId,
        TicketTypeCommand command
    ) {

        Event event = getForUpdate(eventId);

        if (event.status() != EventStatus.DRAFT
                && event.status() != EventStatus.APPROVED) {
            throw new InvalidStateException(
                "Ticket types require a draft or approved event"
            );
        }

        TicketType ticketType = TicketType.create(
            eventId,
            command.name(),
            command.price(),
            command.capacity(),
            Instant.now()
        );

        TicketType saved = ticketTypes.save(ticketType);
        catalog.publishTicket(saved);
        return saved;
    }

    @Override
    @Transactional(readOnly = true)
    public List<TicketType> findTicketTypes(UUID eventId) {

        getPublishedEvent(eventId);

        return ticketTypes.findAll()
            .stream()
            .filter(t -> t.eventId().equals(eventId))
            .toList();
    }

    private Event getForUpdate(UUID id) {

        return events.findByIdForUpdate(id)
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Event not found: " + id
                )
            );
    }

    private Event change(
        UUID id,
        UnaryOperator<Event> operation
    ) {

        Event current = getForUpdate(id);

        Event updated = operation.apply(current);

        if (updated == current) {
            return current;
        }

        return saveAndPublish(updated);
    }

    private Event saveAndPublish(Event event) {

        Event saved = events.save(event);

        catalog.publishEvent(saved);

        return saved;
    }
}

