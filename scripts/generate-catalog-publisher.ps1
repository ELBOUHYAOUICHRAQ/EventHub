
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/event-service/src/main/java/com/eventhub/event"

$path = Join-Path $base `
    "application/usecase/CatalogEventProducer.java"

@'
package com.eventhub.event.application.usecase;

import com.eventhub.event.application.port.out.*;
import com.eventhub.event.domain.model.Event;
import com.eventhub.event.domain.model.TicketType;

import org.springframework.stereotype.Component;

import java.time.Instant;
import java.util.UUID;

@Component
public class CatalogEventProducer {

    private final OutboxPort outbox;

    public CatalogEventProducer(OutboxPort outbox) {
        this.outbox = outbox;
    }

    public void publishEvent(Event event) {

        publish(
            event.id(),
            "EventSnapshot",
            "event.snapshot",
            event,
            event.updatedAt()
        );
    }

    public void publishTicket(TicketType ticket) {

        publish(
            ticket.id(),
            "TicketTypeSnapshot",
            "ticket-type.snapshot",
            ticket,
            ticket.updatedAt()
        );
    }

    private void publish(
        UUID aggregateId,
        String type,
        String key,
        Object payload,
        Instant occurredAt
    ) {

        var message = new MessageEnvelope<>(
            UUID.randomUUID(),
            aggregateId,
            null,
            type,
            1,
            occurredAt,
            payload
        );

        outbox.enqueue(
            aggregateId,
            "eventhub.events",
            key,
            message
        );
    }
}
'@ | Set-Content $path -Encoding ASCII

Write-Host "CatalogEventProducer created" -ForegroundColor Green

# ==========================================
# Connect EventApplicationService
# ==========================================

$path = Join-Path $base `
    "application/usecase/EventApplicationService.java"

$content = Get-Content $path -Raw

if (-not $content.Contains("CatalogEventProducer catalog")) {

    $content = $content.Replace(
        "private final TicketTypeRepositoryPort ticketTypes;",
        "private final TicketTypeRepositoryPort ticketTypes;`n    private final CatalogEventProducer catalog;"
    )

    $content = $content.Replace(
        "TicketTypeRepositoryPort ticketTypes",
        "TicketTypeRepositoryPort ticketTypes"
    )

    $content = [regex]::Replace(
        $content,
        'TicketTypeRepositoryPort ticketTypes\s*\)',
        "TicketTypeRepositoryPort ticketTypes,`n        CatalogEventProducer catalog`n    )"
    )

    $content = $content.Replace(
        "this.ticketTypes = ticketTypes;",
        "this.ticketTypes = ticketTypes;`n        this.catalog = catalog;"
    )

    $content = $content.Replace(
        "return events.save(",
        "return saveAndPublish("
    )

    $content = $content.Replace(
        "return ticketTypes.save(ticketType);",
        @'
TicketType saved = ticketTypes.save(ticketType);
        catalog.publishTicket(saved);
        return saved;
'@
    )

    $index = $content.LastIndexOf("}")

    $helper = @'

    private Event saveAndPublish(Event event) {

        Event saved = events.save(event);

        catalog.publishEvent(saved);

        return saved;
    }

'@

    $content = $content.Insert($index, $helper)

    Set-Content $path $content -Encoding ASCII

    Write-Host "EventApplicationService connected" `
        -ForegroundColor Green
}

# ==========================================
# Connect ReservationApplicationService
# ==========================================

$path = Join-Path $base `
    "application/usecase/ReservationApplicationService.java"

$content = Get-Content $path -Raw

if (-not $content.Contains("CatalogEventProducer catalog")) {

    $content = $content.Replace(
        "private final ReservationRepositoryPort reservations;",
        "private final ReservationRepositoryPort reservations;`n    private final CatalogEventProducer catalog;"
    )

    $content = [regex]::Replace(
        $content,
        'ReservationRepositoryPort reservations\s*\)',
        "ReservationRepositoryPort reservations,`n            CatalogEventProducer catalog)"
    )

    $content = $content.Replace(
        "this.reservations = reservations;",
        "this.reservations = reservations;`n        this.catalog = catalog;"
    )

    $content = $content.Replace(
        "tickets.save(",
        "saveTicketAndPublish("
    )

    $index = $content.LastIndexOf("}")

    $helper = @'

    private void saveTicketAndPublish(TicketType ticket) {

        TicketType saved = tickets.save(ticket);

        catalog.publishTicket(saved);
    }

'@

    $content = $content.Insert($index, $helper)

    Set-Content $path $content -Encoding ASCII

    Write-Host "ReservationApplicationService connected" `
        -ForegroundColor Green
}

Write-Host ""
Write-Host "PASS: CATALOG PUBLISHERS GENERATED" `
    -ForegroundColor Green
