package com.eventhub.payment.domain.model;

public enum PaymentStatus {
    PENDING,
    PROCESSING,
    SUCCEEDED,
    FAILED,
    UNKNOWN,
    REFUNDED
}
