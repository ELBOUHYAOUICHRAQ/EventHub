package com.eventhub.booking.infrastructure.adapter.in.web.dto;

import com.eventhub.booking.domain.model.*;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record OrderResponse(
    UUID id,
    UUID attendeeId,
    UUID eventId,
    List<OrderItem> items,
    BigDecimal totalAmount,
    String currency,
    OrderStatus status,
    UUID paymentId,
    Instant reservationExpiresAt,
    Instant createdAt,
    long version
) {

    public static OrderResponse from(Order order) {

        return new OrderResponse(
            order.getId(),
            order.getAttendeeId(),
            order.getEventId(),
            order.getItems(),
            order.getTotalAmount(),
            order.getCurrency(),
            order.getStatus(),
            order.getPaymentId(),
            order.getReservationExpiresAt(),
            order.getCreatedAt(),
            order.getVersion()
        );
    }
}
