package com.eventhub.event.application.port.in;

import java.util.UUID;

public record ReserveSeatsCommand(
    UUID orderId,
    UUID ticketTypeId,
    int quantity
) {}
