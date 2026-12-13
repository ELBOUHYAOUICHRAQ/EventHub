package com.eventhub.booking.domain.model;

public enum OrderStatus {
    PENDING,
    RESERVED,
    PAYMENT_PENDING,
    PAYMENT_UNKNOWN,
    CONFIRMED,
    FAILED,
    EXPIRED,
    CANCELLATION_PENDING,
    CANCELLED,
    REFUND_PENDING,
    REFUNDED
}
