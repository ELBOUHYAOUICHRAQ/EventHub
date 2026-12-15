package com.eventhub.event.application.usecase;

import com.eventhub.event.application.port.in.*;
import com.eventhub.event.application.port.out.*;
import com.eventhub.event.domain.model.*;
import com.eventhub.event.domain.exception.*;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@Service
@Transactional
public class ReservationApplicationService
        implements ReservationUseCase {

    private final EventRepositoryPort events;
    private final TicketTypeRepositoryPort tickets;
    private final ReservationRepositoryPort reservations;
    private final CatalogEventProducer catalog;

    public ReservationApplicationService(
            EventRepositoryPort events,
            TicketTypeRepositoryPort tickets,
            ReservationRepositoryPort reservations,
            CatalogEventProducer catalog) {

        this.events = events;
        this.tickets = tickets;
        this.reservations = reservations;
        this.catalog = catalog;
    }

    @Override
    public Reservation reserve(ReserveSeatsCommand command) {

        if (command.orderId() == null
                || command.ticketTypeId() == null
                || command.quantity() <= 0) {
            throw new DomainException("Invalid reservation");
        }

        TicketType initial = tickets
            .findById(command.ticketTypeId())
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Ticket type not found"
                )
            );

        Event event = events
            .findByIdForUpdate(initial.eventId())
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Event not found"
                )
            );

        TicketType ticket = lockTicket(initial.id());

        // Check duplicates after acquiring the lock.
        var existing = reservations.findAll()
            .stream()
            .filter(r ->
                r.orderId().equals(command.orderId())
                && r.ticketTypeId().equals(ticket.id())
            )
            .findFirst();

        if (existing.isPresent()) {

            Reservation previous = existing.get();

            if (previous.quantity() != command.quantity()) {
                throw new InvalidStateException(
                    "Conflicting reservation request"
                );
            }

            return previous;
        }

        Instant now = Instant.now();

        if (!event.canAcceptReservations(now)) {
            throw new InvalidStateException(
                "Event is not open for reservations"
            );
        }

        TicketType updated =
            ticket.reserve(command.quantity(), now);

        Reservation reservation = Reservation.hold(
            command.orderId(),
            ticket.id(),
            command.quantity(),
            ticket.price(),
            now
        );

        saveTicketAndPublish(updated);

        return reservations.save(reservation);
    }

    @Override
    public Reservation startPayment(UUID id) {

        Reservation current = lockReservation(id);

        Reservation updated =
            current.startPayment(Instant.now());

        if (updated == current) {
            return current;
        }

        return reservations.save(updated);
    }

    @Override
    public Reservation confirm(UUID id) {

        Reservation initial = get(id);

        TicketType ticket =
            lockTicket(initial.ticketTypeId());

        Reservation current = lockReservation(id);

        Instant now = Instant.now();

        Reservation updated = current.confirm(now);

        if (updated == current) {
            return current;
        }

        saveTicketAndPublish(
            ticket.confirm(current.quantity(), now)
        );

        return reservations.save(updated);
    }

    @Override
    public Reservation release(
            UUID id,
            boolean safeCompensation) {

        Reservation initial = get(id);

        TicketType ticket =
            lockTicket(initial.ticketTypeId());

        Reservation current = lockReservation(id);

        Instant now = Instant.now();

        Reservation updated =
            current.release(safeCompensation, now);

        if (updated == current) {
            return current;
        }

        saveTicketAndPublish(
            ticket.release(current.quantity(), now)
        );

        return reservations.save(updated);
    }

    @Override
    public Reservation expire(UUID id) {

        Reservation initial = get(id);

        TicketType ticket =
            lockTicket(initial.ticketTypeId());

        Reservation current = lockReservation(id);

        Instant now = Instant.now();

        if (!current.canExpire(now)) {
            return current;
        }

        Reservation updated = current.expire(now);

        saveTicketAndPublish(
            ticket.release(current.quantity(), now)
        );

        return reservations.save(updated);
    }

    @Override
    @Transactional(readOnly = true)
    public Reservation get(UUID id) {

        return reservations.findById(id)
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Reservation not found"
                )
            );
    }

    private TicketType lockTicket(UUID id) {

        return tickets.findByIdForUpdate(id)
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Ticket type not found"
                )
            );
    }

    private Reservation lockReservation(UUID id) {

        return reservations.findByIdForUpdate(id)
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Reservation not found"
                )
            );
    }

    private void saveTicketAndPublish(TicketType ticket) {

        TicketType saved = tickets.save(ticket);

        catalog.publishTicket(saved);
    }
}

