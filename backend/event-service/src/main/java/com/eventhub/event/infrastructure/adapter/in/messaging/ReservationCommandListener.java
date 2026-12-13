package com.eventhub.event.infrastructure.adapter.in.messaging;

import com.eventhub.event.application.port.out.MessageEnvelope;
import com.eventhub.event.application.port.out.ReservationMessages.ReserveSeats;
import com.eventhub.event.application.usecase.ReservationMessageHandler;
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

    private final JsonMapper mapper =
        JsonMapper.builder().build();

    public ReservationCommandListener(
        ReservationMessageHandler handler
    ) {
        this.handler = handler;
    }

    @RabbitListener(queues = "event.queue")
    public void receive(Message raw) {

        String routingKey =
            raw.getMessageProperties()
                .getReceivedRoutingKey();

        if (!"event.reserve-seats".equals(routingKey)) {
            throw new AmqpRejectAndDontRequeueException(
                "Unsupported command: " + routingKey
            );
        }

        var message = mapper.readValue(
            raw.getBody(),
            new TypeReference<
                MessageEnvelope<ReserveSeats>
            >() {}
        );

        if (message.schemaVersion() != 1) {
            throw new AmqpRejectAndDontRequeueException(
                "Unsupported schema version"
            );
        }

        try {
            handler.handle(message);
        } catch (DomainException exception) {

            // The failed business transaction has rolled back.
            handler.reject(message, exception.getMessage());
        }
    }
}
