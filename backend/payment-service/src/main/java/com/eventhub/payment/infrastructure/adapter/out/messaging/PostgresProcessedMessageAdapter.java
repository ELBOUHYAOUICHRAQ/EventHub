package com.eventhub.payment.infrastructure.adapter.out.messaging;

import com.eventhub.payment.application.port.out.ProcessedMessagePort;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.annotation.Propagation;

import java.util.UUID;

@Repository
public class PostgresProcessedMessageAdapter
        implements ProcessedMessagePort {

    private final JdbcTemplate jdbc;

    public PostgresProcessedMessageAdapter(
        JdbcTemplate jdbc
    ) {
        this.jdbc = jdbc;
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public boolean register(
        UUID messageId,
        String consumerName
    ) {

        int inserted = jdbc.update(
            """
            INSERT INTO processed_messages (
                message_id,
                consumer_name
            )
            VALUES (?, ?)
            ON CONFLICT DO NOTHING
            """,
            messageId,
            consumerName
        );

        return inserted == 1;
    }
}

