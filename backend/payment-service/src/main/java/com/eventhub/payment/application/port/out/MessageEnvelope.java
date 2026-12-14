package com.eventhub.payment.application.port.out;

import java.time.Instant;
import java.util.UUID;

public record MessageEnvelope<T>(
    UUID messageId,
    UUID correlationId,
    UUID causationId,
    String messageType,
    int schemaVersion,
    Instant occurredAt,
    T payload
) {}

