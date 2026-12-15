package com.eventhub.query.application.port.out;

import tools.jackson.databind.JsonNode;
import java.time.Instant;

public interface CatalogProjectionPort {

    void updateEvent(JsonNode payload, Instant time);

    void updateTicket(JsonNode payload, Instant time);
}
