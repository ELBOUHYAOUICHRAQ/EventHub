
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$services = @(
    @{Name="event-service"; Package="event"},
    @{Name="booking-service"; Package="booking"}
)

foreach ($service in $services) {

    $pkg = "com.eventhub.$($service.Package)"

    $base = Join-Path $root `
        "backend/$($service.Name)/src/main/java/com/eventhub/$($service.Package)"

    function New-JavaFile {
        param(
            [string]$Path,
            [string]$Content
        )

        $fullPath = Join-Path $base $Path

        if (Test-Path $fullPath) {
            Write-Host "Already exists: $Path"
            return
        }

        New-Item -ItemType Directory `
            -Path (Split-Path $fullPath) `
            -Force | Out-Null

        Set-Content -Path $fullPath `
            -Value $Content -Encoding ASCII

        Write-Host "Created: $Path" `
            -ForegroundColor Green
    }

    # 1. Message Envelope

    New-JavaFile "application/port/out/MessageEnvelope.java" @"
package $pkg.application.port.out;

import java.time.Instant;
import java.util.UUID;

public record MessageEnvelope<T>(
    UUID messageId,
    UUID correlationId,
    UUID causationId,
    String messageType,
    int schemaVersion,
    Instant occurredAt,
    T payload
) {}
"@

    # 2. Outbox Port

    New-JavaFile "application/port/out/OutboxPort.java" @"
package $pkg.application.port.out;

import java.util.UUID;

public interface OutboxPort {

    void enqueue(
        UUID aggregateId,
        String exchange,
        String routingKey,
        MessageEnvelope<?> message
    );
}
"@

    # 3. Processed Message Port

    New-JavaFile "application/port/out/ProcessedMessagePort.java" @"
package $pkg.application.port.out;

import java.util.UUID;

public interface ProcessedMessagePort {

    boolean register(
        UUID messageId,
        String consumerName
    );
}
"@

    # 4. PostgreSQL Outbox Adapter

    New-JavaFile "infrastructure/adapter/out/messaging/PostgresOutboxAdapter.java" @"
package $pkg.infrastructure.adapter.out.messaging;

import $pkg.application.port.out.*;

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
"@

    # 5. Idempotent Consumer Adapter

    New-JavaFile "infrastructure/adapter/out/messaging/PostgresProcessedMessageAdapter.java" @"
package $pkg.infrastructure.adapter.out.messaging;

import $pkg.application.port.out.ProcessedMessagePort;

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
"@

    # 6. Messaging Configuration

    New-JavaFile "infrastructure/config/MessagingConfig.java" @"
package $pkg.infrastructure.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

@Configuration
@EnableScheduling
public class MessagingConfig {
}
"@

    # 7. Outbox Publisher

    New-JavaFile "infrastructure/adapter/out/messaging/OutboxPublisher.java" @"
package $pkg.infrastructure.adapter.out.messaging;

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
"@

    Write-Host "$($service.Name): Messaging foundation generated" `
        -ForegroundColor Cyan
}
