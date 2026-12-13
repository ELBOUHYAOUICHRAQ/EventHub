
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/booking-service/src/main/java/com/eventhub/booking"

function New-JavaFile {
    param(
        [string]$Path,
        [string]$Content
    )

    $fullPath = Join-Path $base $Path

    if (Test-Path $fullPath) {
        Write-Host "Already exists: $Path" -ForegroundColor Yellow
        return
    }

    New-Item -ItemType Directory `
        -Path (Split-Path $fullPath) `
        -Force | Out-Null

    Set-Content -Path $fullPath `
        -Value $Content -Encoding ASCII

    Write-Host "Created: $Path" -ForegroundColor Green
}

# 1. Concurrency Exception

New-JavaFile "domain/exception/ConcurrencyException.java" @'
package com.eventhub.booking.domain.exception;

public class ConcurrencyException extends DomainException {

    public ConcurrencyException(String message) {
        super(message);
    }
}
'@

# 2. Event Store Output Port

New-JavaFile "application/port/out/EventStorePort.java" @'
package com.eventhub.booking.application.port.out;

import com.eventhub.booking.domain.event.DomainEvent;

import java.util.List;
import java.util.UUID;

public interface EventStorePort {

    List<DomainEvent> load(
        UUID aggregateId,
        String aggregateType
    );

    void append(
        UUID aggregateId,
        String aggregateType,
        long expectedVersion,
        List<DomainEvent> events
    );
}
'@

# 3. Event Codec

New-JavaFile "infrastructure/adapter/out/eventstore/EventCodec.java" @'
package com.eventhub.booking.infrastructure.adapter.out.eventstore;

import com.eventhub.booking.domain.event.DomainEvent;
import com.eventhub.booking.domain.event.OrderEvents.*;
import com.eventhub.booking.domain.event.TicketEvents.*;

import org.springframework.stereotype.Component;

import tools.jackson.databind.json.JsonMapper;

@Component
public class EventCodec {

    private final JsonMapper mapper =
        JsonMapper.builder().build();

    public String serialize(DomainEvent event) {

        return mapper.writeValueAsString(event);
    }

    public DomainEvent deserialize(
        String eventType,
        String payload
    ) {

        Class<? extends DomainEvent> type =
            switch (eventType) {

                case "OrderCreated" ->
                    OrderCreated.class;

                case "SeatsReserved" ->
                    SeatsReserved.class;

                case "OrderPaymentStarted" ->
                    OrderPaymentStarted.class;

                case "PaymentOutcomeUnknown" ->
                    PaymentOutcomeUnknown.class;

                case "PaymentSucceeded" ->
                    PaymentSucceeded.class;

                case "OrderConfirmed" ->
                    OrderConfirmed.class;

                case "OrderFailed" ->
                    OrderFailed.class;

                case "OrderExpired" ->
                    OrderExpired.class;

                case "CancellationRequested" ->
                    CancellationRequested.class;

                case "OrderCancelled" ->
                    OrderCancelled.class;

                case "RefundRequested" ->
                    RefundRequested.class;

                case "OrderRefunded" ->
                    OrderRefunded.class;

                case "TicketIssued" ->
                    TicketIssued.class;

                case "TicketCheckedIn" ->
                    TicketCheckedIn.class;

                case "TicketCancelled" ->
                    TicketCancelled.class;

                case "TicketDocumentGenerated" ->
                    TicketDocumentGenerated.class;

                case "TicketDocumentFailed" ->
                    TicketDocumentFailed.class;

                default -> throw new IllegalArgumentException(
                    "Unknown event type: " + eventType
                );
            };

        return mapper.readValue(payload, type);
    }
}
'@

# 4. PostgreSQL Event Store

New-JavaFile "infrastructure/adapter/out/eventstore/PostgresEventStore.java" @'
package com.eventhub.booking.infrastructure.adapter.out.eventstore;

import com.eventhub.booking.application.port.out.EventStorePort;
import com.eventhub.booking.domain.event.DomainEvent;
import com.eventhub.booking.domain.exception.ConcurrencyException;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;

@Repository
public class PostgresEventStore implements EventStorePort {

    private final JdbcTemplate jdbc;
    private final EventCodec codec;

    public PostgresEventStore(
        JdbcTemplate jdbc,
        EventCodec codec
    ) {
        this.jdbc = jdbc;
        this.codec = codec;
    }

    @Override
    @Transactional(readOnly = true)
    public List<DomainEvent> load(
        UUID aggregateId,
        String aggregateType
    ) {

        return jdbc.query(
            """
            SELECT event_type, payload::text
            FROM event_store
            WHERE aggregate_id = ?
              AND aggregate_type = ?
            ORDER BY version ASC
            """,
            (rs, rowNum) -> codec.deserialize(
                rs.getString("event_type"),
                rs.getString("payload")
            ),
            aggregateId,
            aggregateType
        );
    }

    @Override
    @Transactional
    public void append(
        UUID aggregateId,
        String aggregateType,
        long expectedVersion,
        List<DomainEvent> events
    ) {

        if (events.isEmpty()) {
            return;
        }

        if (expectedVersion < 0) {
            throw new IllegalArgumentException(
                "Invalid expected version"
            );
        }

        for (DomainEvent event : events) {
            if (!aggregateId.equals(event.aggregateId())) {
                throw new IllegalArgumentException(
                    "Aggregate identifier mismatch"
                );
            }
        }

        if (expectedVersion == 0) {

            jdbc.update(
                """
                INSERT INTO aggregate_versions
                    (aggregate_id, aggregate_type, version)
                VALUES (?, ?, 0)
                ON CONFLICT (aggregate_id) DO NOTHING
                """,
                aggregateId,
                aggregateType
            );
        }

        long newVersion =
            expectedVersion + events.size();

        int updated = jdbc.update(
            """
            UPDATE aggregate_versions
            SET version = ?
            WHERE aggregate_id = ?
              AND aggregate_type = ?
              AND version = ?
            """,
            newVersion,
            aggregateId,
            aggregateType,
            expectedVersion
        );

        if (updated != 1) {
            throw new ConcurrencyException(
                "Aggregate version conflict: " + aggregateId
            );
        }

        long version = expectedVersion;

        for (DomainEvent event : events) {

            version++;

            jdbc.update(
                """
                INSERT INTO event_store (
                    event_id,
                    aggregate_id,
                    aggregate_type,
                    version,
                    event_type,
                    payload,
                    schema_version,
                    occurred_at
                )
                VALUES (?, ?, ?, ?, ?, CAST(? AS JSONB), 1, ?)
                """,
                UUID.randomUUID(),
                aggregateId,
                aggregateType,
                version,
                event.eventType(),
                codec.serialize(event),
                event.occurredAt().atOffset(ZoneOffset.UTC)
            );
        }
    }
}
'@

# 5. Order Repository Port

New-JavaFile "application/port/out/OrderRepositoryPort.java" @'
package com.eventhub.booking.application.port.out;

import com.eventhub.booking.domain.model.Order;

import java.util.Optional;
import java.util.UUID;

public interface OrderRepositoryPort {

    void save(Order order);

    Optional<Order> findById(UUID id);
}
'@

# 6. Order Event Sourcing Repository

New-JavaFile "infrastructure/adapter/out/eventstore/OrderEventStoreRepository.java" @'
package com.eventhub.booking.infrastructure.adapter.out.eventstore;

import com.eventhub.booking.application.port.out.*;
import com.eventhub.booking.domain.model.Order;

import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public class OrderEventStoreRepository
        implements OrderRepositoryPort {

    private final EventStorePort eventStore;

    public OrderEventStoreRepository(
        EventStorePort eventStore
    ) {
        this.eventStore = eventStore;
    }

    @Override
    public void save(Order order) {

        var events = order.pendingEvents();

        long expectedVersion =
            order.getVersion() - events.size();

        eventStore.append(
            order.getId(),
            "ORDER",
            expectedVersion,
            events
        );

        order.markEventsCommitted();
    }

    @Override
    public Optional<Order> findById(UUID id) {

        var history = eventStore.load(id, "ORDER");

        if (history.isEmpty()) {
            return Optional.empty();
        }

        return Optional.of(Order.replay(history));
    }
}
'@

# 7. Ticket Repository Port

New-JavaFile "application/port/out/TicketRepositoryPort.java" @'
package com.eventhub.booking.application.port.out;

import com.eventhub.booking.domain.model.Ticket;

import java.util.Optional;
import java.util.UUID;

public interface TicketRepositoryPort {

    void save(Ticket ticket);

    Optional<Ticket> findById(UUID id);
}
'@

# 8. Ticket Event Sourcing Repository

New-JavaFile "infrastructure/adapter/out/eventstore/TicketEventStoreRepository.java" @'
package com.eventhub.booking.infrastructure.adapter.out.eventstore;

import com.eventhub.booking.application.port.out.*;
import com.eventhub.booking.domain.model.Ticket;

import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public class TicketEventStoreRepository
        implements TicketRepositoryPort {

    private final EventStorePort eventStore;

    public TicketEventStoreRepository(
        EventStorePort eventStore
    ) {
        this.eventStore = eventStore;
    }

    @Override
    public void save(Ticket ticket) {

        var events = ticket.pendingEvents();

        long expectedVersion =
            ticket.getVersion() - events.size();

        eventStore.append(
            ticket.getId(),
            "TICKET",
            expectedVersion,
            events
        );

        ticket.markEventsCommitted();
    }

    @Override
    public Optional<Ticket> findById(UUID id) {

        var history = eventStore.load(id, "TICKET");

        if (history.isEmpty()) {
            return Optional.empty();
        }

        return Optional.of(Ticket.replay(history));
    }
}
'@

Write-Host ""
Write-Host "Booking Event Store generated successfully" `
    -ForegroundColor Green
