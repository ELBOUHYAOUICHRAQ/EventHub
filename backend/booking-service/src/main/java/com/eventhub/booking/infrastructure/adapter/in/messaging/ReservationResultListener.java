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