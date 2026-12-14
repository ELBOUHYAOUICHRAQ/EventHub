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
    private final PaymentEventProducer eventProducer;

    public PaymentTransactionService(
        PaymentRepositoryPort payments,
        PaymentEventProducer eventProducer
    ) {
        this.payments = payments;
        this.eventProducer = eventProducer;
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

        Payment saved = payments.save(updated);

        eventProducer.publish(saved);

        return saved;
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
