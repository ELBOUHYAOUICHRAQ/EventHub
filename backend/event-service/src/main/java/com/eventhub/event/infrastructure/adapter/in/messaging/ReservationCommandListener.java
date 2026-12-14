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