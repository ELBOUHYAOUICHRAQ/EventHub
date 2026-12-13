package com.eventhub.event.domain.model;

import com.eventhub.event.domain.exception.DomainException;
import com.eventhub.event.domain.exception.InsufficientCapacityException;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.util.Objects;
import java.util.UUID;

public record TicketType(
        UUID id,
        UUID eventId,
        String name,
        BigDecimal price,
        int capacity,
        int availableQuantity,
        int reservedQuantity,
        int soldQuantity,
        long version,
        Instant createdAt,
        Instant updatedAt
) {

    public TicketType {

        Objects.requireNonNull(id);
        Objects.requireNonNull(eventId);
        Objects.requireNonNull(price);
        Objects.requireNonNull(createdAt);
        Objects.requireNonNull(updatedAt);

        if (name == null || name.isBlank()) {
            throw new DomainException(
                "Ticket type name is required"
            );
        }

        if (price.signum() < 0) {
            throw new DomainException(
                "Price cannot be negative"
            );
        }

        price = price.setScale(
            2, RoundingMode.UNNECESSARY
        );

        if (price.precision() > 12) {
            throw new DomainException(
                "Price exceeds supported precision"
            );
        }

        if (capacity <= 0) {
            throw new DomainException(
                "Capacity must be positive"
            );
        }

        if (availableQuantity < 0
                || reservedQuantity < 0
                || soldQuantity < 0) {
            throw new DomainException(
                "Inventory quantities cannot be negative"
            );
        }

        long total = (long) availableQuantity
                   + reservedQuantity
                   + soldQuantity;

        if (total != capacity) {
            throw new DomainException(
                "Inventory invariant violated"
            );
        }

        if (version < 0) {
            throw new DomainException("Invalid version");
        }
    }

    public static TicketType create(
            UUID eventId,
            String name,
            BigDecimal price,
            int capacity,
            Instant now
    ) {
        return new TicketType(
            UUID.randomUUID(),
            eventId,
            name,
            price,
            capacity,
            capacity,
            0,
            0,
            0,
            now,
            now
        );
    }

    public TicketType reserve(int quantity, Instant now) {

        requirePositive(quantity);

        if (quantity > availableQuantity) {
            throw new InsufficientCapacityException(
                "Not enough available tickets"
            );
        }

        return updateInventory(
            capacity,
            availableQuantity - quantity,
            reservedQuantity + quantity,
            soldQuantity,
            now
        );
    }

    public TicketType confirm(int quantity, Instant now) {

        requirePositive(quantity);

        if (quantity > reservedQuantity) {
            throw new DomainException(
                "Not enough reserved tickets"
            );
        }

        return updateInventory(
            capacity,
            availableQuantity,
            reservedQuantity - quantity,
            soldQuantity + quantity,
            now
        );
    }

    public TicketType release(int quantity, Instant now) {

        requirePositive(quantity);

        if (quantity > reservedQuantity) {
            throw new DomainException(
                "Cannot release more than reserved"
            );
        }

        return updateInventory(
            capacity,
            availableQuantity + quantity,
            reservedQuantity - quantity,
            soldQuantity,
            now
        );
    }

    public TicketType restoreSold(
            int quantity,
            Instant now
    ) {

        requirePositive(quantity);

        if (quantity > soldQuantity) {
            throw new DomainException(
                "Cannot restore more than sold"
            );
        }

        return updateInventory(
            capacity,
            availableQuantity + quantity,
            reservedQuantity,
            soldQuantity - quantity,
            now
        );
    }

    public TicketType changeCapacity(
            int newCapacity,
            Instant now
    ) {

        if (newCapacity <= 0) {
            throw new DomainException(
                "Capacity must be positive"
            );
        }

        if (newCapacity < reservedQuantity + soldQuantity) {
            throw new DomainException(
                "Capacity cannot be below reserved and sold tickets"
            );
        }

        return updateInventory(
            newCapacity,
            newCapacity - reservedQuantity - soldQuantity,
            reservedQuantity,
            soldQuantity,
            now
        );
    }

    private TicketType updateInventory(
            int newCapacity,
            int available,
            int reserved,
            int sold,
            Instant now
    ) {
        return new TicketType(
            id, eventId, name, price,
            newCapacity, available, reserved, sold,
            version + 1, createdAt, now
        );
    }

    private static void requirePositive(int quantity) {
        if (quantity <= 0) {
            throw new DomainException(
                "Quantity must be positive"
            );
        }
    }
}
