package com.eventhub.booking.domain.model;

import com.eventhub.booking.domain.exception.DomainException;

import java.math.BigDecimal;
import java.util.Objects;
import java.util.UUID;

public record OrderItem(
    UUID ticketTypeId,
    UUID reservationId,
    int quantity,
    BigDecimal unitPrice
) {

    public OrderItem {
        Objects.requireNonNull(ticketTypeId);

        if (quantity <= 0) {
            throw new DomainException(
                "Quantity must be positive"
            );
        }

        if (unitPrice != null && unitPrice.signum() < 0) {
            throw new DomainException(
                "Price cannot be negative"
            );
        }
    }

    public BigDecimal totalAmount() {

        if (unitPrice == null) {
            throw new DomainException(
                "Price has not been accepted yet"
            );
        }

        return unitPrice.multiply(
            BigDecimal.valueOf(quantity)
        );
    }
}
