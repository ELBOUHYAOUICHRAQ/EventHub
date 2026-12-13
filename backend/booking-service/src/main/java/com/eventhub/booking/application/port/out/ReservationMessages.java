package com.eventhub.booking.application.port.out;

import java.util.UUID;
import java.time.Instant;
import java.math.BigDecimal;

public final class ReservationMessages {

    private ReservationMessages() {}

    public record ReserveSeats(
        UUID orderId,
        UUID eventId,
        UUID ticketTypeId,
        int quantity
    ) {}

    public record ReservationHeld(
        UUID orderId,
        UUID reservationId,
        UUID ticketTypeId,
        int quantity,
        BigDecimal unitPrice,
        Instant expiresAt
    ) {}

    public record ReservationRejected(
        UUID orderId,
        String reason
    ) {}
}
