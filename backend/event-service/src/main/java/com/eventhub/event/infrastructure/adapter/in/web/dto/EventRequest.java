package com.eventhub.event.infrastructure.adapter.in.web.dto;

import com.eventhub.event.application.port.in.EventCommand;

import java.time.Instant;
import java.util.UUID;
import com.eventhub.event.security.OwnershipSecurity;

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
            OwnershipSecurity.currentUserId(),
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
