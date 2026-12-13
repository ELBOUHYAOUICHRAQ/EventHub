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
