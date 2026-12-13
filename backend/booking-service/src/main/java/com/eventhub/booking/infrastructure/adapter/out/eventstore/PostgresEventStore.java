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
