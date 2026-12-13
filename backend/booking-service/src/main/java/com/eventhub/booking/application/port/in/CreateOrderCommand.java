package com.eventhub.booking.application.port.in;

import java.util.List;
import java.util.UUID;

public record CreateOrderCommand(
    UUID attendeeId,
    UUID eventId,
    List<Item> items
) {

    public record Item(
        UUID ticketTypeId,
        int quantity
    ) {}
}
