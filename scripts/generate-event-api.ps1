
# EventHub - Event Application and REST API
# Author: Ichraq Elbouhyaoui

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
        Write-Host "Already exists: $Path" -ForegroundColor Yellow
        return
    }

    New-Item -ItemType Directory `
        -Path (Split-Path $fullPath) `
        -Force | Out-Null

    Set-Content -Path $fullPath `
        -Value $Content -Encoding ASCII

    Write-Host "Created: $Path" -ForegroundColor Green
}

# ==========================================
# 1. Event Command
# ==========================================

New-JavaFile "application/port/in/EventCommand.java" @'
package com.eventhub.event.application.port.in;

import java.time.Instant;
import java.util.UUID;

public record EventCommand(
    UUID organizerId,
    String title,
    String description,
    String city,
    String venue,
    String category,
    Instant startDate,
    Instant endDate
) {}
'@

# ==========================================
# 2. Ticket Type Command
# ==========================================

New-JavaFile "application/port/in/TicketTypeCommand.java" @'
package com.eventhub.event.application.port.in;

import java.math.BigDecimal;

public record TicketTypeCommand(
    String name,
    BigDecimal price,
    int capacity
) {}
'@

# ==========================================
# 3. Event Use Case - Input Port
# ==========================================

New-JavaFile "application/port/in/EventUseCase.java" @'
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
'@

# ==========================================
# 4. Event Application Service
# ==========================================

New-JavaFile "application/usecase/EventApplicationService.java" @'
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

    public EventApplicationService(
        EventRepositoryPort events,
        TicketTypeRepositoryPort ticketTypes
    ) {
        this.events = events;
        this.ticketTypes = ticketTypes;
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

        return events.save(event);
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

        return events.save(updated);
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

        return events.save(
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

        return ticketTypes.save(ticketType);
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

        return events.save(updated);
    }
}
'@

# ==========================================
# 5. Event Request DTO
# ==========================================

New-JavaFile "infrastructure/adapter/in/web/dto/EventRequest.java" @'
package com.eventhub.event.infrastructure.adapter.in.web.dto;

import com.eventhub.event.application.port.in.EventCommand;

import java.time.Instant;
import java.util.UUID;

public record EventRequest(
    UUID organizerId,
    String title,
    String description,
    String city,
    String venue,
    String category,
    Instant startDate,
    Instant endDate
) {

    public EventCommand toCommand() {

        return new EventCommand(
            organizerId,
            title,
            description,
            city,
            venue,
            category,
            startDate,
            endDate
        );
    }
}
'@

# ==========================================
# 6. Ticket Type Request DTO
# ==========================================

New-JavaFile "infrastructure/adapter/in/web/dto/TicketTypeRequest.java" @'
package com.eventhub.event.infrastructure.adapter.in.web.dto;

import com.eventhub.event.application.port.in.TicketTypeCommand;

import java.math.BigDecimal;

public record TicketTypeRequest(
    String name,
    BigDecimal price,
    int capacity
) {

    public TicketTypeCommand toCommand() {

        return new TicketTypeCommand(
            name,
            price,
            capacity
        );
    }
}
'@

# ==========================================
# 7. Event REST Controller
# ==========================================

New-JavaFile "infrastructure/adapter/in/web/EventController.java" @'
package com.eventhub.event.infrastructure.adapter.in.web;

import com.eventhub.event.application.port.in.EventUseCase;
import com.eventhub.event.domain.model.Event;
import com.eventhub.event.domain.model.TicketType;
import com.eventhub.event.infrastructure.adapter.in.web.dto.*;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/events")
public class EventController {

    private final EventUseCase useCase;

    public EventController(EventUseCase useCase) {
        this.useCase = useCase;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public Event create(@RequestBody EventRequest request) {
        return useCase.create(request.toCommand());
    }

    @GetMapping
    public List<Event> findPublished() {
        return useCase.findPublished();
    }

    @GetMapping("/{id}")
    public Event getById(@PathVariable UUID id) {
        return useCase.getPublishedEvent(id);
    }

    @PutMapping("/{id}")
    public Event update(
        @PathVariable UUID id,
        @RequestBody EventRequest request
    ) {
        return useCase.update(id, request.toCommand());
    }

    @PostMapping("/{id}/submit")
    public Event submit(@PathVariable UUID id) {
        return useCase.submit(id);
    }

    @PostMapping("/{id}/publish")
    public Event publish(@PathVariable UUID id) {
        return useCase.publish(id);
    }

    @PostMapping("/{id}/suspend")
    public Event suspend(@PathVariable UUID id) {
        return useCase.suspend(id);
    }

    @PostMapping("/{id}/resume")
    public Event resume(@PathVariable UUID id) {
        return useCase.resume(id);
    }

    @PostMapping("/{id}/cancel")
    public Event cancel(@PathVariable UUID id) {
        return useCase.cancel(id);
    }

    @PostMapping("/{id}/ticket-types")
    @ResponseStatus(HttpStatus.CREATED)
    public TicketType createTicketType(
        @PathVariable UUID id,
        @RequestBody TicketTypeRequest request
    ) {
        return useCase.createTicketType(
            id,
            request.toCommand()
        );
    }

    @GetMapping("/{id}/ticket-types")
    public List<TicketType> findTicketTypes(
        @PathVariable UUID id
    ) {
        return useCase.findTicketTypes(id);
    }
}
'@

# ==========================================
# 8. Admin Controller
# ==========================================

New-JavaFile "infrastructure/adapter/in/web/AdminEventController.java" @'
package com.eventhub.event.infrastructure.adapter.in.web;

import com.eventhub.event.application.port.in.EventUseCase;
import com.eventhub.event.domain.model.Event;

import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@RequestMapping("/api/admin/events")
public class AdminEventController {

    private final EventUseCase useCase;

    public AdminEventController(EventUseCase useCase) {
        this.useCase = useCase;
    }

    @PostMapping("/{id}/approve")
    public Event approve(@PathVariable UUID id) {
        return useCase.approve(id);
    }
}
'@

# ==========================================
# 9. Global Exception Handler
# ==========================================

New-JavaFile "infrastructure/adapter/in/web/GlobalExceptionHandler.java" @'
package com.eventhub.event.infrastructure.adapter.in.web;

import com.eventhub.event.domain.exception.*;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.Instant;
import java.util.Map;

@RestControllerAdvice
public class GlobalExceptionHandler {

    @ExceptionHandler(ResourceNotFoundException.class)
    public ResponseEntity<Map<String, Object>> notFound(
        ResourceNotFoundException exception
    ) {
        return error(
            HttpStatus.NOT_FOUND,
            exception.getMessage()
        );
    }

    @ExceptionHandler({
        InvalidStateException.class,
        InsufficientCapacityException.class
    })
    public ResponseEntity<Map<String, Object>> conflict(
        DomainException exception
    ) {
        return error(
            HttpStatus.CONFLICT,
            exception.getMessage()
        );
    }

    @ExceptionHandler(DomainException.class)
    public ResponseEntity<Map<String, Object>> badRequest(
        DomainException exception
    ) {
        return error(
            HttpStatus.BAD_REQUEST,
            exception.getMessage()
        );
    }

    @ExceptionHandler({
        IllegalArgumentException.class,
        ArithmeticException.class,
        NullPointerException.class
    })
    public ResponseEntity<Map<String, Object>> invalidInput(
        RuntimeException exception
    ) {
        return error(
            HttpStatus.BAD_REQUEST,
            "Invalid or missing input"
        );
    }

    private ResponseEntity<Map<String, Object>> error(
        HttpStatus status,
        String message
    ) {

        return ResponseEntity.status(status).body(
            Map.of(
                "timestamp", Instant.now().toString(),
                "status", status.value(),
                "error", status.getReasonPhrase(),
                "message", message
            )
        );
    }
}
'@

Write-Host ""
Write-Host "========================================"
Write-Host "Event API generated successfully" `
    -ForegroundColor Green
Write-Host "========================================"
