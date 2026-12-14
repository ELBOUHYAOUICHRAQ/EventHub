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
