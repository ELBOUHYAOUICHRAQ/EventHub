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
