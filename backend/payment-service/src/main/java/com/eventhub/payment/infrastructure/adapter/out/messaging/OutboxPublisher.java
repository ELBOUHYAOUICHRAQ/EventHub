package com.eventhub.payment.infrastructure.adapter.out.messaging;

import org.springframework.amqp.core.Message;
import org.springframework.amqp.core.MessageProperties;
import org.springframework.amqp.core.MessageDeliveryMode;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.amqp.rabbit.connection.CorrelationData;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

@Component
public class OutboxPublisher {

    private final JdbcTemplate jdbc;
    private final RabbitTemplate rabbit;

    public OutboxPublisher(
        JdbcTemplate jdbc,
        RabbitTemplate rabbit
    ) {
        this.jdbc = jdbc;
        this.rabbit = rabbit;
    }

    private record OutboxMessage(
        UUID id,
        String exchange,
        String routingKey,
        String payload
    ) {}

    @Scheduled(fixedDelay = 2000)
    @Transactional
    public void publishPendingMessages() {

        var messages = jdbc.query(
            """
            SELECT id, exchange_name,
                   routing_key, payload::text
            FROM outbox_events
            WHERE status = 'PENDING'
              AND (
                  next_retry_at IS NULL
                  OR next_retry_at <= NOW()
              )
            ORDER BY created_at
            LIMIT 10
            FOR UPDATE SKIP LOCKED
            """,
            (rs, rowNum) -> new OutboxMessage(
                rs.getObject("id", UUID.class),
                rs.getString("exchange_name"),
                rs.getString("routing_key"),
                rs.getString("payload")
            )
        );

        for (var item : messages) {

            try {

                MessageProperties properties =
                    new MessageProperties();

                properties.setContentType(
                    "application/json"
                );

                properties.setMessageId(
                    item.id().toString()
                );

                properties.setDeliveryMode(
                    MessageDeliveryMode.PERSISTENT
                );

                Message message = new Message(
                    item.payload().getBytes(
                        StandardCharsets.UTF_8
                    ),
                    properties
                );

                CorrelationData correlation =
                    new CorrelationData(
                        item.id().toString()
                    );

                rabbit.send(
                    item.exchange(),
                    item.routingKey(),
                    message,
                    correlation
                );

                var confirm = correlation.getFuture()
                    .get(5, TimeUnit.SECONDS);

                if (!confirm.isAck() ||
                    correlation.getReturned() != null) {

                    throw new IllegalStateException(
                        "Message not accepted or unroutable"
                    );
                }

                jdbc.update(
                    """
                    UPDATE outbox_events
                    SET status = 'PUBLISHED',
                        published_at = NOW()
                    WHERE id = ?
                    """,
                    item.id()
                );

            } catch (Exception exception) {

                if (exception instanceof InterruptedException) {
                    Thread.currentThread().interrupt();
                    throw new IllegalStateException(exception);
                }

                jdbc.update(
                    """
                    UPDATE outbox_events
                    SET retry_count = retry_count + 1,
                        next_retry_at =
                            NOW() + INTERVAL '10 seconds'
                    WHERE id = ?
                    """,
                    item.id()
                );
            }
        }
    }
}

