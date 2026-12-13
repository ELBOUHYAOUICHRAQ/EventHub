package com.eventhub.booking.application.port.out;

import java.util.UUID;

public interface ProcessedMessagePort {

    boolean register(
        UUID messageId,
        String consumerName
    );
}
