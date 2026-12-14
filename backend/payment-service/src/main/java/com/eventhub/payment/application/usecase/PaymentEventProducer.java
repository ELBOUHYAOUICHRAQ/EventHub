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