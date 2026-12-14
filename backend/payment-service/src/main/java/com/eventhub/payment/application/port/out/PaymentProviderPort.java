package com.eventhub.payment.application.port.out;

import java.math.BigDecimal;

public interface PaymentProviderPort {

    enum Outcome {
        SUCCEEDED,
        FAILED,
        UNKNOWN
    }

    record Result(
        Outcome outcome,
        String providerReference,
        String reason
    ) {}

    Result charge(
        String idempotencyKey,
        BigDecimal amount,
        String currency
    );

    Result lookup(String idempotencyKey);

    Result refund(
        String idempotencyKey,
        String providerReference,
        BigDecimal amount
    );
}
