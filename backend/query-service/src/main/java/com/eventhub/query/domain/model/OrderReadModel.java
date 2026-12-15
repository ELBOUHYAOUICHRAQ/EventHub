package com.eventhub.query.domain.model;

import java.util.UUID;
import java.math.BigDecimal;
import java.time.Instant;

public record OrderReadModel(
    UUID id,
    UUID attendeeId,
    UUID eventId,
    BigDecimal totalAmount,
    String currency,
    String status,
    UUID paymentId,
    Instant createdAt
) {}
