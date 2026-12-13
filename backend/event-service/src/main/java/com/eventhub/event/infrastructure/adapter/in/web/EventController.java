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
