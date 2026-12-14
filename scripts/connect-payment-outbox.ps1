
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$source = Join-Path $root `
    "backend/booking-service/src/main/java/com/eventhub/booking"

$target = Join-Path $root `
    "backend/payment-service/src/main/java/com/eventhub/payment"

$encoding = New-Object System.Text.UTF8Encoding($false)

function New-JavaFile {
    param(
        [string]$Path,
        [string]$Content
    )

    $fullPath = Join-Path $target $Path

    if (Test-Path $fullPath) {
        Write-Verbose "Already exists: $Path" -Verbose
        return
    }

    New-Item -ItemType Directory `
        -Path (Split-Path $fullPath) `
        -Force | Out-Null

    [System.IO.File]::WriteAllText(
        $fullPath,
        $Content,
        $encoding
    )

    Write-Verbose "Created: $Path" -Verbose
}

# ==========================================
# 1. Reuse messaging infrastructure
# ==========================================

$files = @(
    "application/port/out/MessageEnvelope.java",
    "application/port/out/OutboxPort.java",
    "application/port/out/ProcessedMessagePort.java",
    "infrastructure/adapter/out/messaging/PostgresOutboxAdapter.java",
    "infrastructure/adapter/out/messaging/PostgresProcessedMessageAdapter.java",
    "infrastructure/adapter/out/messaging/OutboxPublisher.java",
    "infrastructure/config/MessagingConfig.java"
)

foreach ($file in $files) {

    $sourceFile = Join-Path $source $file

    if (-not (Test-Path $sourceFile)) {
        throw "Source file missing: $sourceFile"
    }
}

foreach ($file in $files) {

    $sourceFile = Join-Path $source $file

    $content = Get-Content $sourceFile -Raw

    $content = $content.Replace(
        "com.eventhub.booking",
        "com.eventhub.payment"
    )

    New-JavaFile $file $content
}

# ==========================================
# 2. Payment Event Producer
# ==========================================

New-JavaFile "application/usecase/PaymentEventProducer.java" @'
package com.eventhub.payment.application.usecase;

import com.eventhub.payment.application.port.out.MessageEnvelope;
import com.eventhub.payment.application.port.out.OutboxPort;
import com.eventhub.payment.domain.event.PaymentEvents.*;
import com.eventhub.payment.domain.model.Payment;

import org.springframework.stereotype.Component;

import java.time.Instant;
import java.util.UUID;

@Component
public class PaymentEventProducer {

    private final OutboxPort outbox;

    public PaymentEventProducer(OutboxPort outbox) {
        this.outbox = outbox;
    }

    public void publish(Payment payment) {

        Instant now = Instant.now();

        switch (payment.status()) {

            case SUCCEEDED -> enqueue(
                payment,
                "PaymentSucceeded",
                "payment.succeeded",
                new PaymentSucceeded(
                    payment.id(),
                    payment.orderId(),
                    payment.amount(),
                    payment.currency(),
                    payment.providerReference(),
                    now
                )
            );

            case FAILED -> enqueue(
                payment,
                "PaymentFailed",
                "payment.failed",
                new PaymentFailed(
                    payment.id(),
                    payment.orderId(),
                    payment.failureReason(),
                    now
                )
            );

            case UNKNOWN -> enqueue(
                payment,
                "PaymentUnknown",
                "payment.unknown",
                new PaymentUnknown(
                    payment.id(),
                    payment.orderId(),
                    payment.failureReason(),
                    now
                )
            );

            default -> {
                // Intermediate states do not publish events.
            }
        }
    }

    private void enqueue(
        Payment payment,
        String messageType,
        String routingKey,
        Object payload
    ) {

        var message = new MessageEnvelope<>(
            UUID.randomUUID(),
            payment.orderId(),
            null,
            messageType,
            1,
            Instant.now(),
            payload
        );

        outbox.enqueue(
            payment.orderId(),
            "eventhub.events",
            routingKey,
            message
        );
    }
}
'@

# ==========================================
# 3. Payment Command Listener
# ==========================================

New-JavaFile "infrastructure/adapter/in/messaging/PaymentCommandListener.java" @'
package com.eventhub.payment.infrastructure.adapter.in.messaging;

import com.eventhub.payment.application.port.in.ProcessPaymentCommand;
import com.eventhub.payment.application.port.in.PaymentUseCase;
import com.eventhub.payment.application.port.out.MessageEnvelope;

import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.amqp.AmqpRejectAndDontRequeueException;
import org.springframework.stereotype.Component;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import tools.jackson.databind.json.JsonMapper;
import tools.jackson.core.type.TypeReference;

@Component
public class PaymentCommandListener {

    private static final Logger log =
        LoggerFactory.getLogger(PaymentCommandListener.class);

    private final PaymentUseCase payments;

    private final JsonMapper mapper =
        JsonMapper.builder().build();

    public PaymentCommandListener(
        PaymentUseCase payments
    ) {
        this.payments = payments;
    }

    @RabbitListener(queues = "payment.queue")
    public void receive(Message raw) {

        String routingKey = raw.getMessageProperties()
            .getReceivedRoutingKey();

        if (!"payment.process".equals(routingKey)) {

            throw new AmqpRejectAndDontRequeueException(
                "Unsupported payment command: " + routingKey
            );
        }

        var message = mapper.readValue(
            raw.getBody(),
            new TypeReference<
                MessageEnvelope<ProcessPaymentCommand>
            >() {}
        );

        if (message == null ||
            message.schemaVersion() != 1 ||
            message.payload() == null ||
            !"ProcessPayment".equals(message.messageType())) {

            throw new AmqpRejectAndDontRequeueException(
                "Invalid payment command"
            );
        }

        var command = message.payload();

        log.info(
            "Processing payment for order {}",
            command.orderId()
        );

        var payment = payments.process(command);

        log.info(
            "Payment completed: order={}, status={}",
            payment.orderId(),
            payment.status()
        );
    }
}
'@

# ==========================================
# 4. Connect PaymentTransactionService
# ==========================================

$transactionPath = Join-Path $target `
    "application/usecase/PaymentTransactionService.java"

if (-not (Test-Path $transactionPath)) {
    throw "PaymentTransactionService.java not found"
}

$content = Get-Content $transactionPath -Raw

if ($content.Contains("eventProducer.publish(saved);")) {

    Write-Host "Payment Outbox connection already exists"

} else {

    $required = @(
        "private final PaymentRepositoryPort payments;",
        "this.payments = payments;",
        "return payments.save(updated);"
    )

    foreach ($fragment in $required) {

        if (-not $content.Contains($fragment)) {
            throw "Expected code not found: $fragment"
        }
    }

    $content = $content.Replace(
        "private final PaymentRepositoryPort payments;",
        "private final PaymentRepositoryPort payments;`n    private final PaymentEventProducer eventProducer;"
    )

    $constructorPattern = 'PaymentRepositoryPort payments\s*\)'

    if ([regex]::Matches(
        $content,
        $constructorPattern
    ).Count -ne 1) {

        throw "Unexpected PaymentTransactionService constructor"
    }

    $content = [regex]::Replace(
        $content,
        $constructorPattern,
        "PaymentRepositoryPort payments,`n        PaymentEventProducer eventProducer`n    )"
    )

    $content = $content.Replace(
        "this.payments = payments;",
        "this.payments = payments;`n        this.eventProducer = eventProducer;"
    )

    $content = $content.Replace(
        "return payments.save(updated);",
@'
Payment saved = payments.save(updated);

        eventProducer.publish(saved);

        return saved;
'@
    )

    if (-not $content.Contains(
            "this.eventProducer = eventProducer;"
        ) -or
        -not $content.Contains(
            "eventProducer.publish(saved);"
        )) {

        throw "Cannot connect Payment Service to Outbox"
    }

    [System.IO.File]::WriteAllText(
        $transactionPath,
        $content,
        $encoding
    )

    Write-Host "Payment Service connected to Outbox" `
        -ForegroundColor Green
}

Write-Host ""
Write-Host "========================================"
Write-Host "Payment messaging integration generated" `
    -ForegroundColor Green
Write-Host "========================================"
