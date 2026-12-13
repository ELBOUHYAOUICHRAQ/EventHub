package com.eventhub.booking.domain.event;

import java.time.Instant;
import java.util.UUID;

public final class TicketEvents {

    private TicketEvents() {}

    public record TicketIssued(
        UUID aggregateId,
        UUID orderId,
        UUID eventId,
        UUID ticketTypeId,
        UUID attendeeId,
        String issuanceKey,
        String code,
        Instant occurredAt
    ) implements DomainEvent {}

    public record TicketCheckedIn(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record TicketCancelled(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record TicketDocumentGenerated(
        UUID aggregateId,
        String documentPath,
        Instant occurredAt
    ) implements DomainEvent {}

    public record TicketDocumentFailed(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}
}
