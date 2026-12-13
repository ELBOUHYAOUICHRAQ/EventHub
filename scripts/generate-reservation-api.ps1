
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/event-service/src/main/java/com/eventhub/event"

function New-JavaFile {
    param(
        [string]$Path,
        [string]$Content
    )

    $fullPath = Join-Path $base $Path

    if (Test-Path $fullPath) {
        Write-Host "Already exists: $Path"
        return
    }

    New-Item -ItemType Directory `
        -Path (Split-Path $fullPath) `
        -Force | Out-Null

    Set-Content -Path $fullPath `
        -Value $Content -Encoding ASCII

    Write-Host "Created: $Path" -ForegroundColor Green
}

# 1. ReserveSeatsCommand

New-JavaFile "application/port/in/ReserveSeatsCommand.java" @'
package com.eventhub.event.application.port.in;

import java.util.UUID;

public record ReserveSeatsCommand(
    UUID orderId,
    UUID ticketTypeId,
    int quantity
) {}
'@

# 2. ReservationUseCase

New-JavaFile "application/port/in/ReservationUseCase.java" @'
package com.eventhub.event.application.port.in;

import com.eventhub.event.domain.model.Reservation;
import java.util.UUID;

public interface ReservationUseCase {

    Reservation reserve(ReserveSeatsCommand command);

    Reservation startPayment(UUID id);

    Reservation confirm(UUID id);

    Reservation release(UUID id, boolean safeCompensation);

    Reservation expire(UUID id);

    Reservation get(UUID id);
}
'@

# 3. ReservationApplicationService

New-JavaFile "application/usecase/ReservationApplicationService.java" @'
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

    public ReservationApplicationService(
            EventRepositoryPort events,
            TicketTypeRepositoryPort tickets,
            ReservationRepositoryPort reservations) {

        this.events = events;
        this.tickets = tickets;
        this.reservations = reservations;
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

        tickets.save(updated);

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

        tickets.save(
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

        tickets.save(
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

        tickets.save(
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
}
'@

# 4. Local reservation test controller

New-JavaFile "infrastructure/adapter/in/web/ReservationController.java" @'
package com.eventhub.event.infrastructure.adapter.in.web;

import com.eventhub.event.application.port.in.*;
import com.eventhub.event.domain.model.Reservation;

import org.springframework.context.annotation.Profile;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@Profile("local-test")
@RequestMapping("/api/events/reservations")
public class ReservationController {

    private final ReservationUseCase useCase;

    public ReservationController(
            ReservationUseCase useCase) {
        this.useCase = useCase;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public Reservation reserve(
            @RequestBody ReserveSeatsCommand command) {

        return useCase.reserve(command);
    }

    @GetMapping("/{id}")
    public Reservation get(@PathVariable UUID id) {
        return useCase.get(id);
    }

    @PostMapping("/{id}/start-payment")
    public Reservation startPayment(
            @PathVariable UUID id) {

        return useCase.startPayment(id);
    }

    @PostMapping("/{id}/confirm")
    public Reservation confirm(@PathVariable UUID id) {
        return useCase.confirm(id);
    }

    @PostMapping("/{id}/release")
    public Reservation release(@PathVariable UUID id) {
        return useCase.release(id, true);
    }
}
'@

# 5. Automatic expiration

New-JavaFile "infrastructure/config/ReservationExpirationJob.java" @'
package com.eventhub.event.infrastructure.config;

import com.eventhub.event.application.port.in.ReservationUseCase;
import com.eventhub.event.application.port.out.ReservationRepositoryPort;
import com.eventhub.event.domain.model.Reservation;

import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.time.Instant;

@Component
public class ReservationExpirationJob {

    private static final Logger log =
        LoggerFactory.getLogger(
            ReservationExpirationJob.class
        );

    private final ReservationRepositoryPort repository;
    private final ReservationUseCase useCase;

    public ReservationExpirationJob(
            ReservationRepositoryPort repository,
            ReservationUseCase useCase) {

        this.repository = repository;
        this.useCase = useCase;
    }

    @Scheduled(fixedDelay = 30000)
    public void expireReservations() {

        Instant now = Instant.now();

        for (Reservation reservation : repository.findAll()) {

            if (reservation.canExpire(now)) {

                try {
                    useCase.expire(reservation.id());
                }
                catch (RuntimeException exception) {
                    log.error(
                        "Reservation expiration failed: {}",
                        reservation.id(),
                        exception
                    );
                }
            }
        }
    }
}
'@

# 6. Enable scheduling

New-JavaFile "infrastructure/config/SchedulingConfig.java" @'
package com.eventhub.event.infrastructure.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

@Configuration
@EnableScheduling
public class SchedulingConfig {
}
'@

Write-Host ""
Write-Host "Reservation API generated successfully" `
    -ForegroundColor Green
