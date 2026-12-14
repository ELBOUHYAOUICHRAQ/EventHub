
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$source = Join-Path $root `
    "backend/booking-service/src/main/java/com/eventhub/booking"

$target = Join-Path $root `
    "backend/payment-service/src/main/java/com/eventhub/payment"

$encoding = New-Object System.Text.UTF8Encoding($false)

# ==========================================
# 1. Copy existing messaging infrastructure
# ==========================================

$names = @(
    "MessageEnvelope.java",
    "OutboxPort.java",
    "ProcessedMessagePort.java",
    "PostgresOutboxAdapter.java",
    "PostgresProcessedMessageAdapter.java",
    "OutboxPublisher.java",
    "MessagingConfig.java"
)

foreach ($name in $names) {

    $files = @(Get-ChildItem $source -Recurse -File -Filter $name)

    if ($files.Count -ne 1) {
        throw "Expected exactly one source file: $name"
    }
}

foreach ($name in $names) {

    $file = Get-ChildItem $source -Recurse -File -Filter $name

    $relative = $file.FullName.Substring(
        $source.Length
    ).TrimStart('\','/')

    $destination = Join-Path $target $relative

    if (Test-Path $destination) {
        Write-Host "Already exists: $name"
        continue
    }

    New-Item -ItemType Directory `
        -Path (Split-Path $destination) `
        -Force | Out-Null

    $content = Get-Content $file.FullName -Raw

    $content = $content.Replace(
        "com.eventhub.booking",
        "com.eventhub.payment"
    )

    [System.IO.File]::WriteAllText(
        $destination, $content, $encoding
    )

    Write-Host "Created: $name" -ForegroundColor Green
}

# ==========================================
# 2. Generate PaymentEventProducer
# ==========================================

$producerPath = Join-Path $target `
    "application/usecase/PaymentEventProducer.java"

$producer = @'
package com.eventhub.payment.application.usecase;

import com.eventhub.payment.application.port.out.*;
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

            default -> {}
        }
    }

    private void enqueue(
        Payment payment,
        String type,
        String routingKey,
        Object payload
    ) {

        var message = new MessageEnvelope<>(
            UUID.randomUUID(),
            payment.orderId(),
            null,
            type,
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

if (-not (Test-Path $producerPath)) {

    [System.IO.File]::WriteAllText(
        $producerPath, $producer, $encoding
    )

    Write-Host "PaymentEventProducer created" `
        -ForegroundColor Green
}

# ==========================================
# 3. Connect PaymentTransactionService
# ==========================================

$path = Join-Path $target `
    "application/usecase/PaymentTransactionService.java"

$content = Get-Content $path -Raw

if ($content.Contains("eventProducer.publish(saved);")) {

    Write-Host "Outbox already connected"

} else {

    $required = @(
        "private final PaymentRepositoryPort payments;",
        "this.payments = payments;",
        "return payments.save(updated);"
    )

    foreach ($fragment in $required) {

        if (-not $content.Contains($fragment)) {
            throw "Expected code missing: $fragment"
        }
    }

    $pattern = 'PaymentRepositoryPort payments\s*\)'

    if ([regex]::Matches($content, $pattern).Count -ne 1) {
        throw "Unexpected constructor structure"
    }

    $content = $content.Replace(
        "private final PaymentRepositoryPort payments;",
        "private final PaymentRepositoryPort payments;`n    private final PaymentEventProducer eventProducer;"
    )

    $content = [regex]::Replace(
        $content,
        $pattern,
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

    [System.IO.File]::WriteAllText(
        $path, $content, $encoding
    )

    Write-Host "Payment Outbox connected" `
        -ForegroundColor Green
}

Write-Host ""
Write-Host "========================================"
Write-Host "PAYMENT OUTBOX FIX COMPLETED" `
    -ForegroundColor Green
Write-Host "========================================"
