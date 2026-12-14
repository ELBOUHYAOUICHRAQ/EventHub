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