
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$booking = Join-Path $root `
    "backend/booking-service/src/main/java/com/eventhub/booking"

$eventBase = Join-Path $root `
    "backend/event-service/src/main/java/com/eventhub/event"

$encoding = New-Object System.Text.UTF8Encoding($false)

function Write-Java {
    param(
        [string]$Base,
        [string]$Path,
        [string]$Content
    )

    $fullPath = Join-Path $Base $Path

    New-Item -ItemType Directory `
        -Path (Split-Path $fullPath) `
        -Force | Out-Null

    [System.IO.File]::WriteAllText(
        $fullPath, $Content, $encoding
    )

    Write-Verbose "Generated: $Path" -Verbose
}

# ==========================================
# 1. Shared Saga messaging contracts
# ==========================================

$contracts = @'
package com.eventhub.booking.application.port.out;

import java.util.UUID;
import java.math.BigDecimal;
import java.time.Instant;

public final class SagaMessages {

    private SagaMessages() {}

    public record ReservationCommand(
        UUID orderId,
        UUID reservationId
    ) {}

    public record ReservationResult(
        UUID orderId,
        UUID reservationId
    ) {}

    public record ProcessPayment(
        UUID orderId,
        BigDecimal amount,
        String currency,
        String idempotencyKey
    ) {}

    public record PaymentSucceeded(
        UUID paymentId,
        UUID orderId,
        BigDecimal amount,
        String currency,
        String providerReference,
        Instant occurredAt
    ) {}

    public record PaymentFailed(
        UUID paymentId,
        UUID orderId,
        String reason,
        Instant occurredAt
    ) {}

    public record PaymentUnknown(
        UUID paymentId,
        UUID orderId,
        String reason,
        Instant occurredAt
    ) {}

    public record OrderResult(
        UUID orderId,
        UUID eventId,
        UUID attendeeId,
        BigDecimal amount,
        String currency,
        String status
    ) {}
}
'@

Write-Java $booking `
    "application/port/out/SagaMessages.java" `
    $contracts

Write-Java $eventBase `
    "application/port/out/SagaMessages.java" `
    ($contracts.Replace(
        "com.eventhub.booking",
        "com.eventhub.event"
    ))

# ==========================================
# 2. Booking Saga Orchestrator
# ==========================================

Write-Java $booking `
"application/usecase/SagaOrchestrator.java" @'
package com.eventhub.booking.application.usecase;

import com.eventhub.booking.application.port.out.*;
import com.eventhub.booking.application.port.out.SagaMessages.*;
import com.eventhub.booking.domain.model.*;
import com.eventhub.booking.domain.exception.*;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@Service
@Transactional
public class SagaOrchestrator {

    private final OrderRepositoryPort orders;
    private final OutboxPort outbox;
    private final ProcessedMessagePort processed;

    public SagaOrchestrator(
        OrderRepositoryPort orders,
        OutboxPort outbox,
        ProcessedMessagePort processed
    ) {
        this.orders = orders;
        this.outbox = outbox;
        this.processed = processed;
    }

    public Order start(UUID orderId) {

        Order order = load(orderId);

        if (order.getStatus() == OrderStatus.PAYMENT_PENDING ||
            order.getStatus() == OrderStatus.PAYMENT_UNKNOWN ||
            order.getStatus() == OrderStatus.CONFIRMED) {
            return order;
        }

        if (order.getTotalAmount().signum() <= 0) {
            throw new DomainException(
                "Payment amount must be positive"
            );
        }

        order.startPayment(Instant.now());

        orders.save(order);

        reservationCommand(
            order,
            "StartReservationPayment",
            "event.start-payment",
            null
        );

        return order;
    }

    public void reservationStarted(
        MessageEnvelope<ReservationResult> message
    ) {

        if (!register(message)) {
            return;
        }

        Order order = load(message.payload().orderId());

        validateReservation(
            order, message.payload().reservationId()
        );

        if (order.getStatus() != OrderStatus.PAYMENT_PENDING ||
            order.getPaymentId() != null) {
            return;
        }

        var command = new ProcessPayment(
            order.getId(),
            order.getTotalAmount(),
            order.getCurrency(),
            "payment-" + order.getId()
        );

        send(
            order,
            "eventhub.commands",
            "payment.process",
            "ProcessPayment",
            command,
            message.messageId()
        );
    }

    public void paymentSucceeded(
        MessageEnvelope<PaymentSucceeded> message
    ) {

        if (!register(message)) {
            return;
        }

        var payload = message.payload();

        Order order = load(payload.orderId());

        if (order.getStatus() == OrderStatus.CONFIRMED) {
            return;
        }

        if (!awaitingPayment(order)) {
            throw new InvalidStateException(
                "Order is not awaiting payment"
            );
        }

        if (order.getTotalAmount().compareTo(
                payload.amount()) != 0 ||
            !order.getCurrency().equals(
                payload.currency()) ||
            payload.providerReference() == null ||
            payload.providerReference().isBlank()) {

            throw new DomainException(
                "Payment does not match order"
            );
        }

        order.paymentSucceeded(
            payload.paymentId(),
            Instant.now()
        );

        orders.save(order);

        reservationCommand(
            order,
            "ConfirmReservation",
            "event.confirm-reservation",
            message.messageId()
        );
    }

    public void paymentFailed(
        MessageEnvelope<PaymentFailed> message
    ) {

        if (!register(message)) {
            return;
        }

        Order order = load(message.payload().orderId());

        if (order.getStatus() == OrderStatus.FAILED) {
            return;
        }

        if (!awaitingPayment(order) ||
            order.getPaymentId() != null) {

            throw new InvalidStateException(
                "Order cannot compensate payment"
            );
        }

        reservationCommand(
            order,
            "ReleaseReservation",
            "event.release-reservation",
            message.messageId()
        );
    }

    public void paymentUnknown(
        MessageEnvelope<PaymentUnknown> message
    ) {

        if (!register(message)) {
            return;
        }

        Order order = load(message.payload().orderId());

        if (order.getStatus() == OrderStatus.PAYMENT_PENDING &&
            order.getPaymentId() == null) {

            order.markPaymentUnknown(Instant.now());

            orders.save(order);
        }
    }

    public void reservationConfirmed(
        MessageEnvelope<ReservationResult> message
    ) {

        if (!register(message)) {
            return;
        }

        Order order = load(message.payload().orderId());

        validateReservation(
            order, message.payload().reservationId()
        );

        if (order.getStatus() == OrderStatus.CONFIRMED) {
            return;
        }

        order.confirm(true, Instant.now());

        orders.save(order);

        publishOrder(
            order,
            "OrderConfirmed",
            "order.confirmed",
            message.messageId()
        );
    }

    public void reservationReleased(
        MessageEnvelope<ReservationResult> message
    ) {

        if (!register(message)) {
            return;
        }

        Order order = load(message.payload().orderId());

        validateReservation(
            order, message.payload().reservationId()
        );

        if (order.getStatus() == OrderStatus.FAILED) {
            return;
        }

        if (!awaitingPayment(order) ||
            order.getPaymentId() != null) {
            throw new InvalidStateException(
                "Unexpected reservation release"
            );
        }

        order.fail(
            "Payment failed or reservation unavailable",
            true,
            Instant.now()
        );

        orders.save(order);

        publishOrder(
            order,
            "OrderFailed",
            "order.failed",
            message.messageId()
        );
    }

    private boolean awaitingPayment(Order order) {

        return order.getStatus() == OrderStatus.PAYMENT_PENDING ||
               order.getStatus() == OrderStatus.PAYMENT_UNKNOWN;
    }

    private boolean register(MessageEnvelope<?> message) {

        return processed.register(
            message.messageId(),
            "booking-saga"
        );
    }

    private Order load(UUID id) {

        return orders.findById(id)
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Order not found: " + id
                )
            );
    }

    private UUID reservationId(Order order) {

        if (order.getItems().size() != 1) {
            throw new DomainException(
                "Only one ticket type is supported"
            );
        }

        UUID id = order.getItems().get(0).reservationId();

        if (id == null) {
            throw new DomainException(
                "Reservation not available"
            );
        }

        return id;
    }

    private void validateReservation(
        Order order,
        UUID reservationId
    ) {

        if (!reservationId(order).equals(reservationId)) {
            throw new DomainException(
                "Reservation does not match order"
            );
        }
    }

    private void reservationCommand(
        Order order,
        String type,
        String routingKey,
        UUID causationId
    ) {

        send(
            order,
            "eventhub.commands",
            routingKey,
            type,
            new ReservationCommand(
                order.getId(),
                reservationId(order)
            ),
            causationId
        );
    }

    private void publishOrder(
        Order order,
        String type,
        String routingKey,
        UUID causationId
    ) {

        send(
            order,
            "eventhub.events",
            routingKey,
            type,
            new OrderResult(
                order.getId(),
                order.getEventId(),
                order.getAttendeeId(),
                order.getTotalAmount(),
                order.getCurrency(),
                order.getStatus().name()
            ),
            causationId
        );
    }

    private void send(
        Order order,
        String exchange,
        String routingKey,
        String type,
        Object payload,
        UUID causationId
    ) {

        outbox.enqueue(
            order.getId(),
            exchange,
            routingKey,
            new MessageEnvelope<>(
                UUID.randomUUID(),
                order.getId(),
                causationId,
                type,
                1,
                Instant.now(),
                payload
            )
        );
    }
}
'@

# ==========================================
# 3. Event Service reservation handler
# ==========================================

Write-Java $eventBase `
"application/usecase/ReservationSagaHandler.java" @'
package com.eventhub.event.application.usecase;

import com.eventhub.event.application.port.in.ReservationUseCase;
import com.eventhub.event.application.port.out.*;
import com.eventhub.event.application.port.out.SagaMessages.*;
import com.eventhub.event.domain.model.*;
import com.eventhub.event.domain.exception.DomainException;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@Service
@Transactional
public class ReservationSagaHandler {

    private final ReservationUseCase reservations;
    private final OutboxPort outbox;
    private final ProcessedMessagePort processed;

    public ReservationSagaHandler(
        ReservationUseCase reservations,
        OutboxPort outbox,
        ProcessedMessagePort processed
    ) {
        this.reservations = reservations;
        this.outbox = outbox;
        this.processed = processed;
    }

    public void handle(
        String routingKey,
        MessageEnvelope<ReservationCommand> message
    ) {

        if (!processed.register(
                message.messageId(),
                "reservation-saga")) {
            return;
        }

        var command = message.payload();

        Reservation current = reservations.get(
            command.reservationId()
        );

        if (!current.orderId().equals(command.orderId())) {
            throw new DomainException(
                "Reservation does not belong to order"
            );
        }

        Reservation result;
        String resultKey;
        String resultType;

        switch (routingKey) {

            case "event.start-payment" -> {

                result = reservations.startPayment(
                    current.id()
                );

                resultKey = "reservation.payment-started";
                resultType = "ReservationPaymentStarted";
            }

            case "event.confirm-reservation" -> {

                result = reservations.confirm(
                    current.id()
                );

                resultKey = "reservation.confirmed";
                resultType = "ReservationConfirmed";
            }

            case "event.release-reservation" -> {

                result = reservations.release(
                    current.id(), true
                );

                resultKey = "reservation.released";
                resultType = "ReservationReleased";
            }

            default -> throw new DomainException(
                "Unsupported reservation command"
            );
        }

        outbox.enqueue(
            result.orderId(),
            "eventhub.events",
            resultKey,
            new MessageEnvelope<>(
                UUID.randomUUID(),
                message.correlationId(),
                message.messageId(),
                resultType,
                1,
                Instant.now(),
                new ReservationResult(
                    result.orderId(),
                    result.id()
                )
            )
        );
    }
}
'@

# ==========================================
# 4. Replace Booking RabbitMQ listener
# ==========================================

Write-Java $booking `
"infrastructure/adapter/in/messaging/ReservationResultListener.java" @'
package com.eventhub.booking.infrastructure.adapter.in.messaging;

import com.eventhub.booking.application.port.out.MessageEnvelope;
import com.eventhub.booking.application.port.out.ReservationMessages.*;
import com.eventhub.booking.application.port.out.SagaMessages.*;
import com.eventhub.booking.application.usecase.ReservationResultHandler;
import com.eventhub.booking.application.usecase.SagaOrchestrator;

import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.amqp.AmqpRejectAndDontRequeueException;
import org.springframework.stereotype.Component;

import tools.jackson.databind.json.JsonMapper;
import tools.jackson.core.type.TypeReference;

@Component
public class ReservationResultListener {

    private final ReservationResultHandler handler;
    private final SagaOrchestrator saga;

    private final JsonMapper mapper =
        JsonMapper.builder().build();

    public ReservationResultListener(
        ReservationResultHandler handler,
        SagaOrchestrator saga
    ) {
        this.handler = handler;
        this.saga = saga;
    }

    @RabbitListener(queues = "booking.queue")
    public void receive(Message raw) {

        String key = raw.getMessageProperties()
            .getReceivedRoutingKey();

        switch (key) {

            case "reservation.held" ->
                handler.held(read(raw,
                    new TypeReference<
                        MessageEnvelope<ReservationHeld>
                    >() {}));

            case "reservation.rejected" ->
                handler.rejected(read(raw,
                    new TypeReference<
                        MessageEnvelope<ReservationRejected>
                    >() {}));

            case "reservation.payment-started" ->
                saga.reservationStarted(read(raw,
                    new TypeReference<
                        MessageEnvelope<ReservationResult>
                    >() {}));

            case "reservation.confirmed" ->
                saga.reservationConfirmed(read(raw,
                    new TypeReference<
                        MessageEnvelope<ReservationResult>
                    >() {}));

            case "reservation.released" ->
                saga.reservationReleased(read(raw,
                    new TypeReference<
                        MessageEnvelope<ReservationResult>
                    >() {}));

            case "payment.succeeded" ->
                saga.paymentSucceeded(read(raw,
                    new TypeReference<
                        MessageEnvelope<PaymentSucceeded>
                    >() {}));

            case "payment.failed" ->
                saga.paymentFailed(read(raw,
                    new TypeReference<
                        MessageEnvelope<PaymentFailed>
                    >() {}));

            case "payment.unknown" ->
                saga.paymentUnknown(read(raw,
                    new TypeReference<
                        MessageEnvelope<PaymentUnknown>
                    >() {}));

            default -> throw
                new AmqpRejectAndDontRequeueException(
                    "Unsupported event: " + key
                );
        }
    }

    private <T> MessageEnvelope<T> read(
        Message raw,
        TypeReference<MessageEnvelope<T>> type
    ) {

        MessageEnvelope<T> message =
            mapper.readValue(raw.getBody(), type);

        if (message == null ||
            message.schemaVersion() != 1 ||
            message.messageId() == null ||
            message.payload() == null) {

            throw new AmqpRejectAndDontRequeueException(
                "Invalid message envelope"
            );
        }

        return message;
    }
}
'@

# ==========================================
# 5. Replace Event RabbitMQ listener
# ==========================================

Write-Java $eventBase `
"infrastructure/adapter/in/messaging/ReservationCommandListener.java" @'
package com.eventhub.event.infrastructure.adapter.in.messaging;

import com.eventhub.event.application.port.out.MessageEnvelope;
import com.eventhub.event.application.port.out.ReservationMessages.ReserveSeats;
import com.eventhub.event.application.port.out.SagaMessages.ReservationCommand;
import com.eventhub.event.application.usecase.ReservationMessageHandler;
import com.eventhub.event.application.usecase.ReservationSagaHandler;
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
    private final ReservationSagaHandler saga;

    private final JsonMapper mapper =
        JsonMapper.builder().build();

    public ReservationCommandListener(
        ReservationMessageHandler handler,
        ReservationSagaHandler saga
    ) {
        this.handler = handler;
        this.saga = saga;
    }

    @RabbitListener(queues = "event.queue")
    public void receive(Message raw) {

        String key = raw.getMessageProperties()
            .getReceivedRoutingKey();

        switch (key) {

            case "event.reserve-seats" -> {

                var message = read(raw,
                    new TypeReference<
                        MessageEnvelope<ReserveSeats>
                    >() {});

                try {
                    handler.handle(message);
                } catch (DomainException exception) {
                    handler.reject(
                        message, exception.getMessage()
                    );
                }
            }

            case "event.start-payment",
                 "event.confirm-reservation",
                 "event.release-reservation" -> {

                var message = read(raw,
                    new TypeReference<
                        MessageEnvelope<ReservationCommand>
                    >() {});

                saga.handle(key, message);
            }

            default -> throw
                new AmqpRejectAndDontRequeueException(
                    "Unsupported command: " + key
                );
        }
    }

    private <T> MessageEnvelope<T> read(
        Message raw,
        TypeReference<MessageEnvelope<T>> type
    ) {

        MessageEnvelope<T> message =
            mapper.readValue(raw.getBody(), type);

        if (message == null ||
            message.schemaVersion() != 1 ||
            message.messageId() == null ||
            message.payload() == null) {

            throw new AmqpRejectAndDontRequeueException(
                "Invalid message envelope"
            );
        }

        return message;
    }
}
'@

# ==========================================
# 6. Payment initiation REST endpoint
# ==========================================

Write-Java $booking `
"infrastructure/adapter/in/web/SagaController.java" @'
package com.eventhub.booking.infrastructure.adapter.in.web;

import com.eventhub.booking.application.usecase.SagaOrchestrator;
import com.eventhub.booking.domain.model.Order;

import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@RequestMapping("/api/orders")
public class SagaController {

    private final SagaOrchestrator saga;

    public SagaController(SagaOrchestrator saga) {
        this.saga = saga;
    }

    @PostMapping("/{id}/pay")
    public Order pay(@PathVariable UUID id) {

        return saga.start(id);
    }
}
'@

Write-Host ""
Write-Host "========================================"
Write-Host "Saga integration generated successfully" `
    -ForegroundColor Green
Write-Host "========================================"
