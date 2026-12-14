package com.eventhub.payment.infrastructure.adapter.out.messaging;

import com.eventhub.payment.application.port.out.*;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.annotation.Propagation;

import tools.jackson.databind.json.JsonMapper;

import java.util.UUID;

@Repository
public class PostgresOutboxAdapter
        implements OutboxPort {

    private final JdbcTemplate jdbc;

    private final JsonMapper mapper =
        JsonMapper.builder().build();

    public PostgresOutboxAdapter(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void enqueue(
        UUID aggregateId,
        String exchange,
        String routingKey,
        MessageEnvelope<?> message
    ) {

        String kind =
            exchange.equals("eventhub.commands")
                ? "COMMAND" : "EVENT";

        jdbc.update(
            """
            INSERT INTO outbox_events (
                id,
                aggregate_id,
                exchange_name,
                message_type,
                message_kind,
                routing_key,
                payload,
                status
            )
            VALUES (?, ?, ?, ?, ?, ?, CAST(? AS JSONB), 'PENDING')
            """,
            message.messageId(),
            aggregateId,
            exchange,
            message.messageType(),
            kind,
            routingKey,
            mapper.writeValueAsString(message)
        );
    }
}

