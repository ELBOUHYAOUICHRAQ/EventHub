package com.eventhub.payment.infrastructure.adapter.out.persistence.repository;

import com.eventhub.payment.infrastructure.adapter.out.persistence.entity.RefundEntity;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface RefundJpaRepository
        extends JpaRepository<RefundEntity, UUID> {

    Optional<RefundEntity> findByPaymentId(UUID paymentId);

    Optional<RefundEntity> findByIdempotencyKey(String key);
}
