package com.eventhub.payment.application.port.out;

import java.util.UUID;

public interface ProcessedMessagePort {

    boolean register(
        UUID messageId,
        String consumerName
    );
}

