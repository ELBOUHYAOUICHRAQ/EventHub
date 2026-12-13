package com.eventhub.event.domain.model;

import com.eventhub.event.domain.exception.DomainException;

import java.time.Instant;
import java.util.Objects;
import java.util.UUID;

public record InventoryRestoration(
        UUID id,
        UUID cancellationId,
        UUID orderId,
        UUID ticketTypeId,
        int quantity,
        Instant createdAt
) {

    public InventoryRestoration {

        Objects.requireNonNull(id);
        Objects.requireNonNull(cancellationId);
        Objects.requireNonNull(orderId);
        Objects.requireNonNull(ticketTypeId);
        Objects.requireNonNull(createdAt);

        if (quantity <= 0) {
            throw new DomainException(
                "Restoration quantity must be positive"
            );
        }
    }

    public static InventoryRestoration create(
            UUID cancellationId,
            UUID orderId,
            UUID ticketTypeId,
            int quantity,
            Instant now
    ) {
        return new InventoryRestoration(
            UUID.randomUUID(),
            cancellationId,
            orderId,
            ticketTypeId,
            quantity,
            now
        );
    }
}
