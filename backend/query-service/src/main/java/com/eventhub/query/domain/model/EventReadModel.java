package com.eventhub.query.domain.model;

import java.util.UUID;
import java.time.Instant;

public record EventReadModel(
    UUID id,
    UUID organizerId,
    String title,
    String description,
    String city,
    String venue,
    String category,
    String status,
    Instant startDate,
    Instant endDate
) {}
