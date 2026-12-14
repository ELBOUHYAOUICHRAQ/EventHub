
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/payment-service/src/main/java/com/eventhub/payment"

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

    Write-Host "Created: $Path" -ForegroundColor Green
}

# 1. PaymentStatus

New-JavaFile "domain/model/PaymentStatus.java" @'
package com.eventhub.payment.domain.model;

public enum PaymentStatus {
    PENDING,
    PROCESSING,
    SUCCEEDED,
    FAILED,
    UNKNOWN,
    REFUNDED
}
'@

# 2. RefundStatus

New-JavaFile "domain/model/RefundStatus.java" @'
package com.eventhub.payment.domain.model;

public enum RefundStatus {
    PENDING,
    PROCESSING,
    SUCCEEDED,
    FAILED,
    UNKNOWN
}
'@

# 3. PaymentException

New-JavaFile "domain/exception/PaymentException.java" @'
package com.eventhub.payment.domain.exception;

public class PaymentException extends RuntimeException {

    public PaymentException(String message) {
        super(message);
    }
}
'@

# 4. Payment domain model

New-JavaFile "domain/model/Payment.java" @'
package com.eventhub.payment.domain.model;

import com.eventhub.payment.domain.exception.PaymentException;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.Objects;
import java.util.UUID;

public record Payment(
    UUID id,
    UUID orderId,
    BigDecimal amount,
    String currency,
    String idempotencyKey,
    PaymentStatus status,
    String providerReference,
    String failureReason,
    long version,
    Instant createdAt,
    Instant updatedAt
) {

    public static Payment create(
        UUID orderId,
        BigDecimal amount,
        String currency,
        String idempotencyKey
    ) {

        Objects.requireNonNull(orderId);

        if (amount == null || amount.signum() <= 0) {
            throw new PaymentException(
                "Payment amount must be positive"
            );
        }

        if (!"MAD".equals(currency)) {
            throw new PaymentException(
                "Unsupported currency"
            );
        }

        if (idempotencyKey == null ||
            idempotencyKey.isBlank()) {

            throw new PaymentException(
                "Idempotency key is required"
            );
        }

        Instant now = Instant.now();

        return new Payment(
            UUID.randomUUID(),
            orderId,
            amount,
            currency,
            idempotencyKey,
            PaymentStatus.PENDING,
            null,
            null,
            0,
            now,
            now
        );
    }

    public Payment startProcessing() {

        if (status == PaymentStatus.PROCESSING) {
            return this;
        }

        requireStatus(PaymentStatus.PENDING);

        return transition(
            PaymentStatus.PROCESSING,
            providerReference,
            null
        );
    }

    public Payment succeed(String reference) {

        if (reference == null || reference.isBlank()) {
            throw new PaymentException(
                "Provider reference is required"
            );
        }

        if (status == PaymentStatus.SUCCEEDED) {

            if (Objects.equals(providerReference, reference)) {
                return this;
            }

            throw new PaymentException(
                "Conflicting provider reference"
            );
        }

        requireProcessingState();

        return transition(
            PaymentStatus.SUCCEEDED,
            reference,
            null
        );
    }

    public Payment fail(String reason) {

        if (status == PaymentStatus.FAILED) {
            return this;
        }

        requireProcessingState();

        return transition(
            PaymentStatus.FAILED,
            providerReference,
            reason
        );
    }

    public Payment markUnknown(String reason) {

        if (status == PaymentStatus.UNKNOWN) {
            return this;
        }

        requireStatus(PaymentStatus.PROCESSING);

        return transition(
            PaymentStatus.UNKNOWN,
            providerReference,
            reason
        );
    }

    public Payment markRefunded() {

        if (status == PaymentStatus.REFUNDED) {
            return this;
        }

        requireStatus(PaymentStatus.SUCCEEDED);

        return transition(
            PaymentStatus.REFUNDED,
            providerReference,
            null
        );
    }

    private Payment transition(
        PaymentStatus newStatus,
        String reference,
        String reason
    ) {

        return new Payment(
            id,
            orderId,
            amount,
            currency,
            idempotencyKey,
            newStatus,
            reference,
            reason,
            version + 1,
            createdAt,
            Instant.now()
        );
    }

    private void requireStatus(PaymentStatus expected) {

        if (status != expected) {
            throw new PaymentException(
                "Expected " + expected + " but was " + status
            );
        }
    }

    private void requireProcessingState() {

        if (status != PaymentStatus.PROCESSING &&
            status != PaymentStatus.UNKNOWN) {

            throw new PaymentException(
                "Payment is not awaiting a provider result"
            );
        }
    }
}
'@

# 5. Refund domain model

New-JavaFile "domain/model/Refund.java" @'
package com.eventhub.payment.domain.model;

import com.eventhub.payment.domain.exception.PaymentException;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

public record Refund(
    UUID id,
    UUID paymentId,
    UUID orderId,
    BigDecimal amount,
    String idempotencyKey,
    RefundStatus status,
    String providerReference,
    String reason,
    long version,
    Instant createdAt,
    Instant updatedAt
) {

    public static Refund create(
        Payment payment,
        String idempotencyKey,
        String reason
    ) {

        if (payment.status() != PaymentStatus.SUCCEEDED) {
            throw new PaymentException(
                "Only successful payments can be refunded"
            );
        }

        if (idempotencyKey == null ||
            idempotencyKey.isBlank()) {

            throw new PaymentException(
                "Refund idempotency key is required"
            );
        }

        Instant now = Instant.now();

        return new Refund(
            UUID.randomUUID(),
            payment.id(),
            payment.orderId(),
            payment.amount(),
            idempotencyKey,
            RefundStatus.PENDING,
            null,
            reason,
            0,
            now,
            now
        );
    }

    public Refund startProcessing() {

        if (status != RefundStatus.PENDING) {
            throw new PaymentException(
                "Refund is not pending"
            );
        }

        return transition(
            RefundStatus.PROCESSING,
            providerReference
        );
    }

    public Refund succeed(String reference) {

        if (reference == null || reference.isBlank()) {
            throw new PaymentException(
                "Refund reference is required"
            );
        }

        if (status == RefundStatus.SUCCEEDED &&
            reference.equals(providerReference)) {
            return this;
        }

        requireProcessingState();

        return transition(
            RefundStatus.SUCCEEDED,
            reference
        );
    }

    public Refund fail() {

        if (status == RefundStatus.FAILED) {
            return this;
        }

        requireProcessingState();

        return transition(
            RefundStatus.FAILED,
            providerReference
        );
    }

    public Refund markUnknown() {

        if (status == RefundStatus.UNKNOWN) {
            return this;
        }

        requireProcessingState();

        return transition(
            RefundStatus.UNKNOWN,
            providerReference
        );
    }

    private void requireProcessingState() {

        if (status != RefundStatus.PROCESSING &&
            status != RefundStatus.UNKNOWN) {

            throw new PaymentException(
                "Invalid refund state"
            );
        }
    }

    private Refund transition(
        RefundStatus newStatus,
        String reference
    ) {

        return new Refund(
            id,
            paymentId,
            orderId,
            amount,
            idempotencyKey,
            newStatus,
            reference,
            reason,
            version + 1,
            createdAt,
            Instant.now()
        );
    }
}
'@

# 6. Payment events

New-JavaFile "domain/event/PaymentEvents.java" @'
package com.eventhub.payment.domain.event;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

public final class PaymentEvents {

    private PaymentEvents() {}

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

    public record RefundSucceeded(
        UUID refundId,
        UUID paymentId,
        UUID orderId,
        BigDecimal amount,
        Instant occurredAt
    ) {}
}
'@

# 7. Payment Provider Port

New-JavaFile "application/port/out/PaymentProviderPort.java" @'
package com.eventhub.payment.application.port.out;

import java.math.BigDecimal;

public interface PaymentProviderPort {

    enum Outcome {
        SUCCEEDED,
        FAILED,
        UNKNOWN
    }

    record Result(
        Outcome outcome,
        String providerReference,
        String reason
    ) {}

    Result charge(
        String idempotencyKey,
        BigDecimal amount,
        String currency
    );

    Result lookup(String idempotencyKey);

    Result refund(
        String idempotencyKey,
        String providerReference,
        BigDecimal amount
    );
}
'@

# 8. Payment Repository Port

New-JavaFile "application/port/out/PaymentRepositoryPort.java" @'
package com.eventhub.payment.application.port.out;

import com.eventhub.payment.domain.model.Payment;

import java.util.Optional;
import java.util.UUID;

public interface PaymentRepositoryPort {

    Payment save(Payment payment);

    Optional<Payment> findById(UUID id);

    Optional<Payment> findByOrderId(UUID orderId);

    Optional<Payment> findByIdempotencyKey(String key);
}
'@

Write-Host ""
Write-Host "========================================"
Write-Host "Payment domain generated successfully" `
    -ForegroundColor Green
Write-Host "========================================"
