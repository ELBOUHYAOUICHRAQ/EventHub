
# EventHub - Event Domain Models
# Author: Ichraq Elbouhyaoui

$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/event-service/src/main/java/com/eventhub/event/domain/model"

New-Item -Path $base -ItemType Directory -Force | Out-Null

function New-JavaFile {
    param(
        [string]$Name,
        [string]$Content
    )

    $path = Join-Path $base $Name

    if (Test-Path $path) {
        Write-Host "Already exists: $Name" -ForegroundColor Yellow
        return
    }

    Set-Content -Path $path -Value $Content -Encoding ASCII

    Write-Host "Created: $Name" -ForegroundColor Green
}

# ==========================================
# 1. ReservationStatus.java
# ==========================================

New-JavaFile "ReservationStatus.java" @'
package com.eventhub.event.domain.model;

public enum ReservationStatus {
    HELD,
    PAYMENT_PENDING,
    CONFIRMED,
    RELEASED,
    EXPIRED
}
'@

# ==========================================
# 2. Event.java
# ==========================================

New-JavaFile "Event.java" @'
package com.eventhub.event.domain.model;

import com.eventhub.event.domain.exception.DomainException;
import com.eventhub.event.domain.exception.InvalidStateException;

import java.time.Instant;
import java.util.Objects;
import java.util.UUID;

public record Event(
        UUID id,
        UUID organizerId,
        String title,
        String description,
        String city,
        String venue,
        String category,
        Instant startDate,
        Instant endDate,
        EventStatus status,
        long version,
        Instant createdAt,
        Instant updatedAt
) {

    public Event {
        Objects.requireNonNull(id);
        Objects.requireNonNull(organizerId);
        Objects.requireNonNull(startDate);
        Objects.requireNonNull(endDate);
        Objects.requireNonNull(status);
        Objects.requireNonNull(createdAt);
        Objects.requireNonNull(updatedAt);

        requireText(title, "Title");
        requireText(description, "Description");
        requireText(city, "City");
        requireText(venue, "Venue");
        requireText(category, "Category");

        if (!endDate.isAfter(startDate)) {
            throw new DomainException(
                "End date must be after start date"
            );
        }

        if (version < 0) {
            throw new DomainException("Invalid version");
        }
    }

    public static Event create(
            UUID organizerId,
            String title,
            String description,
            String city,
            String venue,
            String category,
            Instant startDate,
            Instant endDate,
            Instant now
    ) {

        if (!startDate.isAfter(now)) {
            throw new DomainException(
                "Event must start in the future"
            );
        }

        return new Event(
            UUID.randomUUID(),
            organizerId,
            title,
            description,
            city,
            venue,
            category,
            startDate,
            endDate,
            EventStatus.DRAFT,
            0,
            now,
            now
        );
    }

    public Event submit(Instant now) {
        requireStatus(EventStatus.DRAFT);
        return transition(EventStatus.PENDING_APPROVAL, now);
    }

    public Event approve(Instant now) {
        requireStatus(EventStatus.PENDING_APPROVAL);
        return transition(EventStatus.APPROVED, now);
    }

    public Event publish(boolean hasTicketTypes, Instant now) {
        requireStatus(EventStatus.APPROVED);

        if (!hasTicketTypes) {
            throw new DomainException(
                "Event must have at least one ticket type"
            );
        }

        if (!startDate.isAfter(now)) {
            throw new InvalidStateException(
                "Cannot publish an event that has started"
            );
        }

        return transition(EventStatus.PUBLISHED, now);
    }

    public Event suspend(Instant now) {
        requireStatus(EventStatus.PUBLISHED);
        return transition(EventStatus.SUSPENDED, now);
    }

    public Event resume(Instant now) {
        requireStatus(EventStatus.SUSPENDED);

        if (!startDate.isAfter(now)) {
            throw new InvalidStateException(
                "Event has already started"
            );
        }

        return transition(EventStatus.PUBLISHED, now);
    }

    public Event cancel(Instant now) {

        if (status == EventStatus.CANCELLED) {
            return this;
        }

        if (status == EventStatus.COMPLETED) {
            throw new InvalidStateException(
                "Completed event cannot be cancelled"
            );
        }

        return transition(EventStatus.CANCELLED, now);
    }

    public Event complete(Instant now) {

        if (status != EventStatus.PUBLISHED
                && status != EventStatus.SUSPENDED) {
            throw new InvalidStateException(
                "Event cannot be completed"
            );
        }

        if (now.isBefore(endDate)) {
            throw new InvalidStateException(
                "Event has not ended"
            );
        }

        return transition(EventStatus.COMPLETED, now);
    }

    public boolean canAcceptReservations(Instant now) {
        return status == EventStatus.PUBLISHED
                && now.isBefore(startDate);
    }

    private Event transition(
            EventStatus newStatus,
            Instant now
    ) {
        return new Event(
            id, organizerId, title, description,
            city, venue, category,
            startDate, endDate,
            newStatus, version + 1,
            createdAt, now
        );
    }

    private void requireStatus(EventStatus expected) {
        if (status != expected) {
            throw new InvalidStateException(
                "Expected " + expected + " but was " + status
            );
        }
    }

    private static void requireText(
            String value,
            String field
    ) {
        if (value == null || value.isBlank()) {
            throw new DomainException(
                field + " is required"
            );
        }
    }
}
'@

# ==========================================
# 3. TicketType.java
# ==========================================

New-JavaFile "TicketType.java" @'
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
'@

# ==========================================
# 4. Reservation.java
# ==========================================

New-JavaFile "Reservation.java" @'
package com.eventhub.event.domain.model;

import com.eventhub.event.domain.exception.DomainException;
import com.eventhub.event.domain.exception.InvalidStateException;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.Duration;
import java.util.Objects;
import java.util.UUID;

public record Reservation(
        UUID id,
        UUID orderId,
        UUID ticketTypeId,
        int quantity,
        BigDecimal unitPrice,
        String currency,
        ReservationStatus status,
        Instant expiresAt,
        Instant paymentStartedAt,
        long version,
        Instant createdAt,
        Instant updatedAt
) {

    public static final Duration HOLD_DURATION =
            Duration.ofMinutes(10);

    public Reservation {

        Objects.requireNonNull(id);
        Objects.requireNonNull(orderId);
        Objects.requireNonNull(ticketTypeId);
        Objects.requireNonNull(unitPrice);
        Objects.requireNonNull(status);
        Objects.requireNonNull(expiresAt);
        Objects.requireNonNull(createdAt);
        Objects.requireNonNull(updatedAt);

        if (quantity <= 0) {
            throw new DomainException(
                "Quantity must be positive"
            );
        }

        if (unitPrice.signum() < 0) {
            throw new DomainException(
                "Unit price cannot be negative"
            );
        }

        unitPrice = unitPrice.setScale(
            2, RoundingMode.UNNECESSARY
        );

        if (unitPrice.precision() > 12) {
            throw new DomainException(
                "Unit price exceeds supported precision"
            );
        }

        if (!"MAD".equals(currency)) {
            throw new DomainException(
                "Only MAD currency is supported"
            );
        }

        if (!expiresAt.isAfter(createdAt)) {
            throw new DomainException(
                "Invalid expiration date"
            );
        }

        if (version < 0) {
            throw new DomainException("Invalid version");
        }

        if ((status == ReservationStatus.PAYMENT_PENDING
                || status == ReservationStatus.CONFIRMED)
                && paymentStartedAt == null) {
            throw new DomainException(
                "Payment start timestamp is required"
            );
        }
    }

    public static Reservation hold(
            UUID orderId,
            UUID ticketTypeId,
            int quantity,
            BigDecimal unitPrice,
            Instant now
    ) {
        return new Reservation(
            UUID.randomUUID(),
            orderId,
            ticketTypeId,
            quantity,
            unitPrice,
            "MAD",
            ReservationStatus.HELD,
            now.plus(HOLD_DURATION),
            null,
            0,
            now,
            now
        );
    }

    public Reservation startPayment(Instant now) {

        if (status == ReservationStatus.PAYMENT_PENDING) {
            return this;
        }

        requireStatus(ReservationStatus.HELD);

        if (hasReachedDeadline(now)) {
            throw new InvalidStateException(
                "Reservation has expired"
            );
        }

        return transition(
            ReservationStatus.PAYMENT_PENDING,
            now,
            now
        );
    }

    public Reservation confirm(Instant now) {

        if (status == ReservationStatus.CONFIRMED) {
            return this;
        }

        requireStatus(ReservationStatus.PAYMENT_PENDING);

        return transition(
            ReservationStatus.CONFIRMED,
            paymentStartedAt,
            now
        );
    }

    public Reservation expire(Instant now) {

        if (status == ReservationStatus.EXPIRED) {
            return this;
        }

        requireStatus(ReservationStatus.HELD);

        if (!hasReachedDeadline(now)) {
            throw new InvalidStateException(
                "Reservation is not expired yet"
            );
        }

        return transition(
            ReservationStatus.EXPIRED,
            null,
            now
        );
    }

    public Reservation release(
            boolean safeCompensation,
            Instant now
    ) {

        if (status == ReservationStatus.RELEASED
                || status == ReservationStatus.EXPIRED) {
            return this;
        }

        if (status == ReservationStatus.PAYMENT_PENDING
                && !safeCompensation) {
            throw new InvalidStateException(
                "Payment outcome must be reconciled"
            );
        }

        if (status != ReservationStatus.HELD
                && status != ReservationStatus.PAYMENT_PENDING) {
            throw new InvalidStateException(
                "Reservation cannot be released"
            );
        }

        return transition(
            ReservationStatus.RELEASED,
            paymentStartedAt,
            now
        );
    }

    public boolean hasReachedDeadline(Instant now) {
        return !now.isBefore(expiresAt);
    }

    public boolean canExpire(Instant now) {
        return status == ReservationStatus.HELD
                && hasReachedDeadline(now);
    }

    public BigDecimal totalAmount() {
        return unitPrice.multiply(
            BigDecimal.valueOf(quantity)
        );
    }

    private Reservation transition(
            ReservationStatus newStatus,
            Instant paymentStart,
            Instant now
    ) {
        return new Reservation(
            id, orderId, ticketTypeId,
            quantity, unitPrice, currency,
            newStatus, expiresAt, paymentStart,
            version + 1, createdAt, now
        );
    }

    private void requireStatus(
            ReservationStatus expected
    ) {
        if (status != expected) {
            throw new InvalidStateException(
                "Expected " + expected + " but was " + status
            );
        }
    }
}
'@

# ==========================================
# 5. InventoryRestoration.java
# ==========================================

New-JavaFile "InventoryRestoration.java" @'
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
'@

Write-Host ""
Write-Host "========================================"
Write-Host "Event domain models generated successfully" `
    -ForegroundColor Green
Write-Host "========================================"
