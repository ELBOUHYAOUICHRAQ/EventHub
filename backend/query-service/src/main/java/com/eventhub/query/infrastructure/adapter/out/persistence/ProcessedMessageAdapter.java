package com.eventhub.query.infrastructure.adapter.out.persistence;

import com.eventhub.query.application.port.out.ProcessedMessagePort;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.UUID;

@Repository
public class ProcessedMessageAdapter
        implements ProcessedMessagePort {

    private final JdbcTemplate jdbc;

    public ProcessedMessageAdapter(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public boolean register(UUID messageId) {

        int inserted = jdbc.update("""
            INSERT INTO query_processed_messages(message_id)
            VALUES (?)
            ON CONFLICT (message_id) DO NOTHING
            """, messageId);

        return inserted == 1;
    }
}
