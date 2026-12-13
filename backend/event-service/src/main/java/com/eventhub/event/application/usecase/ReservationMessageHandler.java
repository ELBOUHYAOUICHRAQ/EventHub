package com.eventhub.event.application.usecase;

import com.eventhub.event.application.port.in.*;
import com.eventhub.event.application.port.out.*;
import com.eventhub.event.application.port.out.ReservationMessages.*;
import com.eventhub.event.domain.exception.*;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@Service
public class ReservationMessageHandler {

    private final ReservationUseCase reservations;
    private final TicketTypeRepositoryPort tickets;
    private final ProcessedMessagePort processed;
    private final OutboxPort outbox;

    public ReservationMessageHandler(
        ReservationUseCase reservations,
        TicketTypeRepositoryPort tickets,
        ProcessedMessagePort processed,
        OutboxPort outbox
    ) {
        this.reservations = reservations;
        this.tickets = tickets;
        this.processed = processed;
        this.outbox = outbox;
    }

    @Transactional
    public void handle(
        MessageEnvelope<ReserveSeats> message
    ) {

        if (!processed.register(
                message.messageId(),
                "reserve-seats")) {
            return;
        }

        var command = message.payload();

        var ticket = tickets.findById(
            command.ticketTypeId()
        ).orElseThrow(() ->
            new ResourceNotFoundException(
                "Ticket type not found"
            )
        );

        if (!ticket.eventId().equals(command.eventId())) {
            throw new DomainException(
                "Ticket type does not belong to event"
            );
        }

        var reservation = reservations.reserve(
            new ReserveSeatsCommand(
                command.orderId(),
                command.ticketTypeId(),
                command.quantity()
            )
        );

        var payload = new ReservationHeld(
            reservation.orderId(),
            reservation.id(),
            reservation.ticketTypeId(),
            reservation.quantity(),
            reservation.unitPrice(),
            reservation.expiresAt()
        );

        var response = new MessageEnvelope<>(
            UUID.randomUUID(),
            message.correlationId(),
            message.messageId(),
            "ReservationHeld",
            1,
            Instant.now(),
            payload
        );

        outbox.enqueue(
            command.orderId(),
            "eventhub.events",
            "reservation.held",
            response
        );
    }

    @Transactional
    public void reject(
        MessageEnvelope<ReserveSeats> message,
        String reason
    ) {

        if (!processed.register(
                message.messageId(),
                "reserve-seats")) {
            return;
        }

        var payload = new ReservationRejected(
            message.payload().orderId(),
            reason
        );

        var response = new MessageEnvelope<>(
            UUID.randomUUID(),
            message.correlationId(),
            message.messageId(),
            "ReservationRejected",
            1,
            Instant.now(),
            payload
        );

        outbox.enqueue(
            message.payload().orderId(),
            "eventhub.events",
            "reservation.rejected",
            response
        );
    }
}
