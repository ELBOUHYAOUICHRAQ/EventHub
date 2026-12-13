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
