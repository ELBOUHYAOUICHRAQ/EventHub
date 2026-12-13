package com.eventhub.booking.domain.model;

import com.eventhub.booking.domain.event.DomainEvent;
import com.eventhub.booking.domain.event.TicketEvents.*;
import com.eventhub.booking.domain.exception.*;

import java.time.Instant;
import java.util.*;

public class Ticket {

    private UUID id;
    private UUID orderId;
    private UUID eventId;
    private UUID ticketTypeId;
    private UUID attendeeId;

    private String issuanceKey;
    private String code;

    private TicketStatus status;
    private DocumentStatus documentStatus;

    private String documentPath;

    private Instant issuedAt;
    private Instant checkedInAt;

    private long version;

    private final List<DomainEvent> pendingEvents =
        new ArrayList<>();

    private Ticket() {}

    public static Ticket issue(
        UUID orderId,
        UUID eventId,
        UUID ticketTypeId,
        UUID attendeeId,
        String issuanceKey,
        Instant now
    ) {

        Objects.requireNonNull(orderId);
        Objects.requireNonNull(eventId);
        Objects.requireNonNull(ticketTypeId);
        Objects.requireNonNull(attendeeId);

        if (issuanceKey == null || issuanceKey.isBlank()) {
            throw new DomainException(
                "Issuance key is required"
            );
        }

        Ticket ticket = new Ticket();

        ticket.raise(new TicketIssued(
            UUID.randomUUID(),
            orderId,
            eventId,
            ticketTypeId,
            attendeeId,
            issuanceKey,
            UUID.randomUUID().toString(),
            now
        ));

        return ticket;
    }

    public void checkIn(Instant now) {

        if (status != TicketStatus.ISSUED) {
            throw new InvalidStateException(
                "Ticket cannot be checked in"
            );
        }

        raise(new TicketCheckedIn(id, now));
    }

    public void cancel(Instant now) {

        if (status == TicketStatus.CANCELLED) {
            return;
        }

        if (status == TicketStatus.CHECKED_IN) {
            throw new InvalidStateException(
                "Used ticket cannot be cancelled"
            );
        }

        raise(new TicketCancelled(id, now));
    }

    public void documentGenerated(
        String path,
        Instant now
    ) {

        if (status == TicketStatus.CANCELLED) {
            throw new InvalidStateException(
                "Ticket is cancelled"
            );
        }

        if (path == null || path.isBlank()) {
            throw new DomainException(
                "Document path is required"
            );
        }

        if (documentStatus == DocumentStatus.GENERATED) {

            if (Objects.equals(documentPath, path)) {
                return;
            }

            throw new InvalidStateException(
                "Document already generated"
            );
        }

        raise(new TicketDocumentGenerated(
            id, path, now
        ));
    }

    public void documentFailed(Instant now) {

        if (documentStatus == DocumentStatus.GENERATED ||
            documentStatus == DocumentStatus.FAILED ||
            status == TicketStatus.CANCELLED) {
            return;
        }

        raise(new TicketDocumentFailed(id, now));
    }

    private void raise(DomainEvent event) {

        apply(event);
        pendingEvents.add(event);
    }

    private void apply(DomainEvent event) {

        if (event instanceof TicketIssued e) {

            if (id != null) {
                throw new DomainException(
                    "Ticket already initialized"
                );
            }

            id = e.aggregateId();
            orderId = e.orderId();
            eventId = e.eventId();
            ticketTypeId = e.ticketTypeId();
            attendeeId = e.attendeeId();
            issuanceKey = e.issuanceKey();
            code = e.code();
            issuedAt = e.occurredAt();

            status = TicketStatus.ISSUED;
            documentStatus = DocumentStatus.PENDING;

        } else {

            if (!Objects.equals(id, event.aggregateId())) {
                throw new DomainException(
                    "Invalid ticket identifier"
                );
            }

            if (event instanceof TicketCheckedIn e) {

                status = TicketStatus.CHECKED_IN;
                checkedInAt = e.occurredAt();

            } else if (event instanceof TicketCancelled) {

                status = TicketStatus.CANCELLED;

            } else if (event instanceof TicketDocumentGenerated e) {

                documentStatus = DocumentStatus.GENERATED;
                documentPath = e.documentPath();

            } else if (event instanceof TicketDocumentFailed) {

                documentStatus = DocumentStatus.FAILED;

            } else {
                throw new DomainException(
                    "Unsupported ticket event"
                );
            }
        }

        version++;
    }

    public static Ticket replay(
        List<DomainEvent> history
    ) {

        if (history == null || history.isEmpty()) {
            throw new DomainException(
                "Ticket history is empty"
            );
        }

        Ticket ticket = new Ticket();

        for (DomainEvent event : history) {
            ticket.apply(event);
        }

        return ticket;
    }

    public List<DomainEvent> pendingEvents() {
        return List.copyOf(pendingEvents);
    }

    public void markEventsCommitted() {
        pendingEvents.clear();
    }

    public UUID getId() { return id; }
    public UUID getOrderId() { return orderId; }
    public UUID getEventId() { return eventId; }
    public UUID getTicketTypeId() { return ticketTypeId; }
    public UUID getAttendeeId() { return attendeeId; }
    public String getIssuanceKey() { return issuanceKey; }
    public String getCode() { return code; }
    public TicketStatus getStatus() { return status; }
    public DocumentStatus getDocumentStatus() {
        return documentStatus;
    }
    public String getDocumentPath() { return documentPath; }
    public Instant getIssuedAt() { return issuedAt; }
    public Instant getCheckedInAt() { return checkedInAt; }
    public long getVersion() { return version; }
}
