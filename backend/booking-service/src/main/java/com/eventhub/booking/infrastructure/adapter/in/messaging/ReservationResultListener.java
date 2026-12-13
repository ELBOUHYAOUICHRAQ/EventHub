package com.eventhub.booking.infrastructure.adapter.in.messaging;

import com.eventhub.booking.application.port.out.MessageEnvelope;
import com.eventhub.booking.application.port.out.ReservationMessages.*;
import com.eventhub.booking.application.usecase.ReservationResultHandler;

import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.amqp.AmqpRejectAndDontRequeueException;
import org.springframework.stereotype.Component;

import tools.jackson.databind.json.JsonMapper;
import tools.jackson.core.type.TypeReference;

@Component
public class ReservationResultListener {

    private final ReservationResultHandler handler;

    private final JsonMapper mapper =
        JsonMapper.builder().build();

    public ReservationResultListener(
        ReservationResultHandler handler
    ) {
        this.handler = handler;
    }

    @RabbitListener(queues = "booking.queue")
    public void receive(Message raw) {

        String routingKey =
            raw.getMessageProperties()
                .getReceivedRoutingKey();

        switch (routingKey) {

            case "reservation.held" -> {

                var message = mapper.readValue(
                    raw.getBody(),
                    new TypeReference<
                        MessageEnvelope<ReservationHeld>
                    >() {}
                );

                if (message.schemaVersion() != 1) {
                    throw new AmqpRejectAndDontRequeueException(
                        "Unsupported schema version"
                    );
                }

                handler.held(message);
            }

            case "reservation.rejected" -> {

                var message = mapper.readValue(
                    raw.getBody(),
                    new TypeReference<
                        MessageEnvelope<ReservationRejected>
                    >() {}
                );

                if (message.schemaVersion() != 1) {
                    throw new AmqpRejectAndDontRequeueException(
                        "Unsupported schema version"
                    );
                }

                handler.rejected(message);
            }

            default -> throw
                new AmqpRejectAndDontRequeueException(
                    "Unsupported event: " + routingKey
                );
        }
    }
}
