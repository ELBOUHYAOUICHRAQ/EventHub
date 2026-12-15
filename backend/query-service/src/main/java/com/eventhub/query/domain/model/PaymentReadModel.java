package com.eventhub.query.domain.model;

import java.util.UUID;
import java.math.BigDecimal;

public record PaymentReadModel(
    UUID id,
    UUID orderId,
    BigDecimal amount,
    String currency,
    String status,
    String providerReference,
    String failureReason
) {}
