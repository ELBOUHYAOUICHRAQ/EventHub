package com.eventhub.query.application.port.out;

import java.util.UUID;
import java.time.Instant;
import java.math.BigDecimal;

public interface ProjectionPort {

    void updateOrder(
        UUID orderId,
        UUID eventId,
        UUID attendeeId,
        BigDecimal amount,
        String currency,
        String status,
        Instant occurredAt
    );

    void updatePayment(
        UUID paymentId,
        UUID orderId,
        BigDecimal amount,
        String currency,
        String status,
        String providerReference,
        String reason,
        Instant occurredAt
    );

    void updateReservation(
        UUID reservationId,
        UUID orderId,
        UUID ticketTypeId,
        Integer quantity,
        String status,
        Instant expiresAt,
        Instant occurredAt
    );
}
