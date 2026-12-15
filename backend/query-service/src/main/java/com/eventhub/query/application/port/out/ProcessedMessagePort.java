package com.eventhub.query.application.port.out;

import java.util.UUID;

public interface ProcessedMessagePort {

    boolean register(UUID messageId);
}
