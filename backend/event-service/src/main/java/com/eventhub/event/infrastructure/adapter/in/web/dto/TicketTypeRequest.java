package com.eventhub.event.infrastructure.adapter.in.web.dto;

import com.eventhub.event.application.port.in.TicketTypeCommand;

import java.math.BigDecimal;

public record TicketTypeRequest(
    String name,
    BigDecimal price,
    int capacity
) {

    public TicketTypeCommand toCommand() {

        return new TicketTypeCommand(
            name,
            price,
            capacity
        );
    }
}
