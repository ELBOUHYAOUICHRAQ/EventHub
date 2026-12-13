package com.eventhub.event.application.port.in;

import java.math.BigDecimal;

public record TicketTypeCommand(
    String name,
    BigDecimal price,
    int capacity
) {}
