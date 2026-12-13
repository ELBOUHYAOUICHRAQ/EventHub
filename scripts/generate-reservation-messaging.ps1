
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

function New-JavaFile {
    param(
        [string]$Service,
        [string]$Package,
        [string]$Path,
        [string]$Content
    )

    $base = Join-Path $root `
        "backend/$Service/src/main/java/com/eventhub/$Package"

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

    Write-Host "Created: $Path" -ForegroundColor Green
}

# ==========================================
# 1. Shared message contracts
# ==========================================

foreach ($service in @("event", "booking")) {

    New-JavaFile "$service-service" $service `
        "application/port/out/ReservationMessages.java" @"
package com.eventhub.$service.application.port.out;

import java.util.UUID;
import java.time.Instant;
import java.math.BigDecimal;

public final class ReservationMessages {

    private ReservationMessages() {}

    public record ReserveSeats(
        UUID orderId,
        UUID eventId,
        UUID ticketTypeId,
        int quantity
    ) {}

    public record ReservationHeld(
        UUID orderId,
        UUID reservationId,
        UUID ticketTypeId,
        int quantity,
        BigDecimal unitPrice,
        Instant expiresAt
    ) {}

    public record ReservationRejected(
        UUID orderId,
        String reason
    ) {}
}
"@
}

# ==========================================
# 2. Booking Reservation Producer
# ==========================================

New-JavaFile "booking-service" "booking" `
    "application/usecase/ReservationCommandProducer.java" @'
package com.eventhub.booking.application.usecase;

import com.eventhub.booking.application.port.out.*;
import com.eventhub.booking.application.port.out.ReservationMessages.*;
import com.eventhub.booking.domain.model.Order;

import org.springframework.stereotype.Component;

import java.time.Instant;
import java.util.UUID;

@Component
public class ReservationCommandProducer {

    private final OutboxPort outbox;

    public ReservationCommandProducer(OutboxPort outbox) {
        this.outbox = outbox;
    }

    public void send(Order order) {

        var item = order.getItems().get(0);

        var command = new ReserveSeats(
            order.getId(),
            order.getEventId(),
            item.ticketTypeId(),
            item.quantity()
        );

        var message = new MessageEnvelope<>(
            UUID.randomUUID(),
            order.getId(),
            null,
            "ReserveSeats",
            1,
            Instant.now(),
            command
        );

        outbox.enqueue(
            order.getId(),
            "eventhub.commands",
            "event.reserve-seats",
            message
        );
    }
}
'@

# ==========================================
# 3. Event Reservation Message Handler
# ==========================================

New-JavaFile "event-service" "event" `
    "application/usecase/ReservationMessageHandler.java" @'
package com.eventhub.event.application.usecase;

import com.eventhub.event.application.port.in.*;
import com.eventhub.event.application.port.out.*;
import com.eventhub.event.application.port.out.ReservationMessages.*;
import com.eventhub.event.domain.exception.*;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@Service
public class ReservationMessageHandler {

    private final ReservationUseCase reservations;
    private final TicketTypeRepositoryPort tickets;
    private final ProcessedMessagePort processed;
    private final OutboxPort outbox;

    public ReservationMessageHandler(
        ReservationUseCase reservations,
        TicketTypeRepositoryPort tickets,
        ProcessedMessagePort processed,
        OutboxPort outbox
    ) {
        this.reservations = reservations;
        this.tickets = tickets;
        this.processed = processed;
        this.outbox = outbox;
    }

    @Transactional
    public void handle(
        MessageEnvelope<ReserveSeats> message
    ) {

        if (!processed.register(
                message.messageId(),
                "reserve-seats")) {
            return;
        }

        var command = message.payload();

        var ticket = tickets.findById(
            command.ticketTypeId()
        ).orElseThrow(() ->
            new ResourceNotFoundException(
                "Ticket type not found"
            )
        );

        if (!ticket.eventId().equals(command.eventId())) {
            throw new DomainException(
                "Ticket type does not belong to event"
            );
        }

        var reservation = reservations.reserve(
            new ReserveSeatsCommand(
                command.orderId(),
                command.ticketTypeId(),
                command.quantity()
            )
        );

        var payload = new ReservationHeld(
            reservation.orderId(),
            reservation.id(),
            reservation.ticketTypeId(),
            reservation.quantity(),
            reservation.unitPrice(),
            reservation.expiresAt()
        );

        var response = new MessageEnvelope<>(
            UUID.randomUUID(),
            message.correlationId(),
            message.messageId(),
            "ReservationHeld",
            1,
            Instant.now(),
            payload
        );

        outbox.enqueue(
            command.orderId(),
            "eventhub.events",
            "reservation.held",
            response
        );
    }

    @Transactional
    public void reject(
        MessageEnvelope<ReserveSeats> message,
        String reason
    ) {

        if (!processed.register(
                message.messageId(),
                "reserve-seats")) {
            return;
        }

        var payload = new ReservationRejected(
            message.payload().orderId(),
            reason
        );

        var response = new MessageEnvelope<>(
            UUID.randomUUID(),
            message.correlationId(),
            message.messageId(),
            "ReservationRejected",
            1,
            Instant.now(),
            payload
        );

        outbox.enqueue(
            message.payload().orderId(),
            "eventhub.events",
            "reservation.rejected",
            response
        );
    }
}
'@

# ==========================================
# 4. Event RabbitMQ Listener
# ==========================================

New-JavaFile "event-service" "event" `
    "infrastructure/adapter/in/messaging/ReservationCommandListener.java" @'
package com.eventhub.event.infrastructure.adapter.in.messaging;

import com.eventhub.event.application.port.out.MessageEnvelope;
import com.eventhub.event.application.port.out.ReservationMessages.ReserveSeats;
import com.eventhub.event.application.usecase.ReservationMessageHandler;
import com.eventhub.event.domain.exception.DomainException;

import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.amqp.AmqpRejectAndDontRequeueException;
import org.springframework.stereotype.Component;

import tools.jackson.databind.json.JsonMapper;
import tools.jackson.core.type.TypeReference;

@Component
public class ReservationCommandListener {

    private final ReservationMessageHandler handler;

    private final JsonMapper mapper =
        JsonMapper.builder().build();

    public ReservationCommandListener(
        ReservationMessageHandler handler
    ) {
        this.handler = handler;
    }

    @RabbitListener(queues = "event.queue")
    public void receive(Message raw) {

        String routingKey =
            raw.getMessageProperties()
                .getReceivedRoutingKey();

        if (!"event.reserve-seats".equals(routingKey)) {
            throw new AmqpRejectAndDontRequeueException(
                "Unsupported command: " + routingKey
            );
        }

        var message = mapper.readValue(
            raw.getBody(),
            new TypeReference<
                MessageEnvelope<ReserveSeats>
            >() {}
        );

        if (message.schemaVersion() != 1) {
            throw new AmqpRejectAndDontRequeueException(
                "Unsupported schema version"
            );
        }

        try {
            handler.handle(message);
        } catch (DomainException exception) {

            // The failed business transaction has rolled back.
            handler.reject(message, exception.getMessage());
        }
    }
}
'@

# ==========================================
# 5. Booking Reservation Handler
# ==========================================

New-JavaFile "booking-service" "booking" `
    "application/usecase/ReservationResultHandler.java" @'
package com.eventhub.booking.application.usecase;

import com.eventhub.booking.application.port.out.*;
import com.eventhub.booking.application.port.out.ReservationMessages.*;
import com.eventhub.booking.domain.model.*;
import com.eventhub.booking.domain.exception.*;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;

@Service
public class ReservationResultHandler {

    private final OrderRepositoryPort orders;
    private final ProcessedMessagePort processed;

    public ReservationResultHandler(
        OrderRepositoryPort orders,
        ProcessedMessagePort processed
    ) {
        this.orders = orders;
        this.processed = processed;
    }

    @Transactional
    public void held(
        MessageEnvelope<ReservationHeld> message
    ) {

        if (!processed.register(
                message.messageId(),
                "reservation-result")) {
            return;
        }

        var payload = message.payload();

        Order order = orders.findById(payload.orderId())
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Order not found"
                )
            );

        if (order.getStatus() != OrderStatus.PENDING) {
            return;
        }

        var item = new OrderItem(
            payload.ticketTypeId(),
            payload.reservationId(),
            payload.quantity(),
            payload.unitPrice()
        );

        order.reserve(
            List.of(item),
            payload.expiresAt(),
            Instant.now()
        );

        orders.save(order);
    }

    @Transactional
    public void rejected(
        MessageEnvelope<ReservationRejected> message
    ) {

        if (!processed.register(
                message.messageId(),
                "reservation-result")) {
            return;
        }

        var payload = message.payload();

        Order order = orders.findById(payload.orderId())
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Order not found"
                )
            );

        if (order.getStatus() != OrderStatus.PENDING) {
            return;
        }

        order.fail(
            payload.reason(),
            true,
            Instant.now()
        );

        orders.save(order);
    }
}
'@

# ==========================================
# 6. Booking RabbitMQ Listener
# ==========================================

New-JavaFile "booking-service" "booking" `
    "infrastructure/adapter/in/messaging/ReservationResultListener.java" @'
package com.eventhub.booking.infrastructure.adapter.in.messaging;

import com.eventhub.booking.application.port.out.MessageEnvelope;
import com.eventhub.booking.application.port.out.ReservationMessages.*;
import com.eventhub.booking.application.usecase.ReservationResultHandler;

import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.amqp.AmqpRejectAndDontRequeueException;
import org.springframework.stereotype.Component;

import tools.jackson.databind.json.JsonMapper;
import tools.jackson.core.type.TypeReference;

@Component
public class ReservationResultListener {

    private final ReservationResultHandler handler;

    private final JsonMapper mapper =
        JsonMapper.builder().build();

    public ReservationResultListener(
        ReservationResultHandler handler
    ) {
        this.handler = handler;
    }

    @RabbitListener(queues = "booking.queue")
    public void receive(Message raw) {

        String routingKey =
            raw.getMessageProperties()
                .getReceivedRoutingKey();

        switch (routingKey) {

            case "reservation.held" -> {

                var message = mapper.readValue(
                    raw.getBody(),
                    new TypeReference<
                        MessageEnvelope<ReservationHeld>
                    >() {}
                );

                if (message.schemaVersion() != 1) {
                    throw new AmqpRejectAndDontRequeueException(
                        "Unsupported schema version"
                    );
                }

                handler.held(message);
            }

            case "reservation.rejected" -> {

                var message = mapper.readValue(
                    raw.getBody(),
                    new TypeReference<
                        MessageEnvelope<ReservationRejected>
                    >() {}
                );

                if (message.schemaVersion() != 1) {
                    throw new AmqpRejectAndDontRequeueException(
                        "Unsupported schema version"
                    );
                }

                handler.rejected(message);
            }

            default -> throw
                new AmqpRejectAndDontRequeueException(
                    "Unsupported event: " + routingKey
                );
        }
    }
}
'@

Write-Host ""
Write-Host "Reservation messaging generated successfully" `
    -ForegroundColor Green
