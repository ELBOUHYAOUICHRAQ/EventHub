package com.eventhub.payment.application.port.out;

import com.eventhub.payment.domain.model.Refund;

import java.util.Optional;
import java.util.UUID;

public interface RefundRepositoryPort {

    Refund save(Refund refund);

    Optional<Refund> findById(UUID id);

    Optional<Refund> findByPaymentId(UUID paymentId);

    Optional<Refund> findByIdempotencyKey(String key);
}
