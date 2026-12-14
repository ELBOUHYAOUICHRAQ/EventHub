package com.eventhub.payment.application.port.out;

import java.util.UUID;

public interface OutboxPort {

    void enqueue(
        UUID aggregateId,
        String exchange,
        String routingKey,
        MessageEnvelope<?> message
    );
}

