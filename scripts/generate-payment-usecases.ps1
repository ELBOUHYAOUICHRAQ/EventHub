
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

# ==========================================
# 1. Process Payment Command
# ==========================================

New-JavaFile "application/port/in/ProcessPaymentCommand.java" @'
package com.eventhub.payment.application.port.in;

import java.math.BigDecimal;
import java.util.UUID;

public record ProcessPaymentCommand(
    UUID orderId,
    BigDecimal amount,
    String currency,
    String idempotencyKey
) {}
'@

# ==========================================
# 2. Payment Use Case
# ==========================================

New-JavaFile "application/port/in/PaymentUseCase.java" @'
package com.eventhub.payment.application.port.in;

import com.eventhub.payment.domain.model.Payment;

import java.util.UUID;

public interface PaymentUseCase {

    Payment process(ProcessPaymentCommand command);

    Payment get(UUID paymentId);

    Payment getByOrderId(UUID orderId);

    Payment reconcile(UUID paymentId);
}
'@

# ==========================================
# 3. Payment Transaction Service
# ==========================================

New-JavaFile "application/usecase/PaymentTransactionService.java" @'
package com.eventhub.payment.application.usecase;

import com.eventhub.payment.application.port.in.ProcessPaymentCommand;
import com.eventhub.payment.application.port.out.*;
import com.eventhub.payment.domain.model.*;
import com.eventhub.payment.domain.exception.PaymentException;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

@Service
public class PaymentTransactionService {

    private final PaymentRepositoryPort payments;

    public PaymentTransactionService(
        PaymentRepositoryPort payments
    ) {
        this.payments = payments;
    }

    @Transactional
    public Payment prepare(ProcessPaymentCommand command) {

        var existing = payments.findByOrderId(
            command.orderId()
        );

        if (existing.isPresent()) {

            Payment payment = existing.get();

            validateExisting(payment, command);

            return payment;
        }

        if (payments.findByIdempotencyKey(
                command.idempotencyKey()).isPresent()) {

            throw new PaymentException(
                "Idempotency key already used"
            );
        }

        Payment payment = Payment.create(
            command.orderId(),
            command.amount(),
            command.currency(),
            command.idempotencyKey()
        );

        return payments.save(payment);
    }

    @Transactional
    public Payment start(UUID paymentId) {

        Payment payment = get(paymentId);

        if (payment.status() != PaymentStatus.PENDING) {
            return payment;
        }

        return payments.save(
            payment.startProcessing()
        );
    }

    @Transactional
    public Payment complete(
        UUID paymentId,
        PaymentProviderPort.Result result
    ) {

        Payment payment = get(paymentId);

        if (payment.status() == PaymentStatus.SUCCEEDED ||
            payment.status() == PaymentStatus.FAILED ||
            payment.status() == PaymentStatus.REFUNDED) {

            return payment;
        }

        Payment updated = switch (result.outcome()) {

            case SUCCEEDED ->
                payment.succeed(
                    result.providerReference()
                );

            case FAILED ->
                payment.fail(result.reason());

            case UNKNOWN ->
                payment.markUnknown(result.reason());
        };

        if (updated.equals(payment)) {
            return payment;
        }

        return payments.save(updated);
    }

    @Transactional(readOnly = true)
    public Payment get(UUID paymentId) {

        return payments.findById(paymentId)
            .orElseThrow(() ->
                new PaymentException(
                    "Payment not found"
                )
            );
    }

    @Transactional(readOnly = true)
    public Payment getByOrderId(UUID orderId) {

        return payments.findByOrderId(orderId)
            .orElseThrow(() ->
                new PaymentException(
                    "Payment not found for order"
                )
            );
    }

    private void validateExisting(
        Payment payment,
        ProcessPaymentCommand command
    ) {

        if (!payment.idempotencyKey().equals(
                command.idempotencyKey()) ||
            payment.amount().compareTo(
                command.amount()) != 0 ||
            !payment.currency().equals(
                command.currency())) {

            throw new PaymentException(
                "Conflicting payment request"
            );
        }
    }
}
'@

# ==========================================
# 4. Payment Application Service
# ==========================================

New-JavaFile "application/usecase/PaymentApplicationService.java" @'
package com.eventhub.payment.application.usecase;

import com.eventhub.payment.application.port.in.*;
import com.eventhub.payment.application.port.out.PaymentProviderPort;
import com.eventhub.payment.domain.model.*;
import com.eventhub.payment.domain.exception.PaymentException;

import org.springframework.stereotype.Service;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.dao.OptimisticLockingFailureException;

import java.util.UUID;

@Service
public class PaymentApplicationService
        implements PaymentUseCase {

    private final PaymentTransactionService transactions;
    private final PaymentProviderPort provider;

    public PaymentApplicationService(
        PaymentTransactionService transactions,
        PaymentProviderPort provider
    ) {

        this.transactions = transactions;
        this.provider = provider;
    }

    @Override
    public Payment process(
        ProcessPaymentCommand command
    ) {

        validate(command);

        Payment payment;

        try {
            payment = transactions.prepare(command);
        } catch (DataIntegrityViolationException exception) {

            // Another transaction may have inserted it.
            payment = transactions.prepare(command);
        }

        if (isTerminal(payment)) {
            return payment;
        }

        if (payment.status() == PaymentStatus.UNKNOWN) {
            return reconcile(payment.id());
        }

        try {
            payment = transactions.start(payment.id());
        } catch (OptimisticLockingFailureException exception) {
            payment = transactions.get(payment.id());
        }

        if (isTerminal(payment)) {
            return payment;
        }

        if (payment.status() == PaymentStatus.UNKNOWN) {
            return reconcile(payment.id());
        }

        // External HTTP call outside the database transaction.
        // The provider enforces the same idempotency key.
        var result = provider.charge(
            payment.idempotencyKey(),
            payment.amount(),
            payment.currency()
        );

        return saveResult(payment.id(), result);
    }

    @Override
    public Payment reconcile(UUID paymentId) {

        Payment payment = transactions.get(paymentId);

        if (isTerminal(payment)) {
            return payment;
        }

        if (payment.status() != PaymentStatus.UNKNOWN &&
            payment.status() != PaymentStatus.PROCESSING) {

            throw new PaymentException(
                "Payment cannot be reconciled yet"
            );
        }

        var result = provider.lookup(
            payment.idempotencyKey()
        );

        return saveResult(payment.id(), result);
    }

    private Payment saveResult(
        UUID paymentId,
        PaymentProviderPort.Result result
    ) {

        try {

            return transactions.complete(
                paymentId, result
            );

        } catch (OptimisticLockingFailureException exception) {

            return transactions.complete(
                paymentId, result
            );
        }
    }

    @Override
    public Payment get(UUID paymentId) {
        return transactions.get(paymentId);
    }

    @Override
    public Payment getByOrderId(UUID orderId) {
        return transactions.getByOrderId(orderId);
    }

    private boolean isTerminal(Payment payment) {

        return payment.status() == PaymentStatus.SUCCEEDED ||
               payment.status() == PaymentStatus.FAILED ||
               payment.status() == PaymentStatus.REFUNDED;
    }

    private void validate(ProcessPaymentCommand command) {

        if (command == null ||
            command.orderId() == null ||
            command.amount() == null ||
            command.amount().signum() <= 0 ||
            command.amount().stripTrailingZeros().scale() > 2 ||
            command.amount().precision() -
                command.amount().scale() > 17 ||
            !"MAD".equals(command.currency()) ||
            command.idempotencyKey() == null ||
            command.idempotencyKey().isBlank() ||
            command.idempotencyKey().length() > 255) {

            throw new PaymentException(
                "Invalid payment command"
            );
        }
    }
}
'@

# ==========================================
# 5. Payment Controller
# ==========================================

New-JavaFile "infrastructure/adapter/in/web/PaymentController.java" @'
package com.eventhub.payment.infrastructure.adapter.in.web;

import com.eventhub.payment.application.port.in.PaymentUseCase;
import com.eventhub.payment.domain.model.Payment;

import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@RequestMapping("/api/payments")
public class PaymentController {

    private final PaymentUseCase useCase;

    public PaymentController(PaymentUseCase useCase) {
        this.useCase = useCase;
    }

    @GetMapping("/{id}")
    public Payment get(@PathVariable UUID id) {
        return useCase.get(id);
    }

    @GetMapping("/order/{orderId}")
    public Payment getByOrder(
        @PathVariable UUID orderId
    ) {
        return useCase.getByOrderId(orderId);
    }
}
'@

# ==========================================
# 6. Local Test Controller
# ==========================================

New-JavaFile "infrastructure/adapter/in/web/PaymentTestController.java" @'
package com.eventhub.payment.infrastructure.adapter.in.web;

import com.eventhub.payment.application.port.in.*;
import com.eventhub.payment.domain.model.Payment;

import org.springframework.context.annotation.Profile;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@Profile("local-test")
@RequestMapping("/api/payments/test")
public class PaymentTestController {

    private final PaymentUseCase useCase;

    public PaymentTestController(PaymentUseCase useCase) {
        this.useCase = useCase;
    }

    @PostMapping("/process")
    public Payment process(
        @RequestBody ProcessPaymentCommand command
    ) {

        return useCase.process(command);
    }

    @PostMapping("/{id}/reconcile")
    public Payment reconcile(@PathVariable UUID id) {

        return useCase.reconcile(id);
    }
}
'@

# ==========================================
# 7. Exception Handler
# ==========================================

New-JavaFile "infrastructure/adapter/in/web/GlobalExceptionHandler.java" @'
package com.eventhub.payment.infrastructure.adapter.in.web;

import com.eventhub.payment.domain.exception.PaymentException;

import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestControllerAdvice
public class GlobalExceptionHandler {

    @ExceptionHandler(PaymentException.class)
    public ResponseEntity<Map<String, Object>> handle(
        PaymentException exception
    ) {

        return ResponseEntity.badRequest().body(
            Map.of(
                "status", 400,
                "message", exception.getMessage()
            )
        );
    }
}
'@

Write-Host ""
Write-Host "========================================"
Write-Host "Payment use cases generated successfully" `
    -ForegroundColor Green
Write-Host "========================================"
