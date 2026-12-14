package com.eventhub.payment.infrastructure.adapter.out.persistence.repository;

import com.eventhub.payment.infrastructure.adapter.out.persistence.entity.PaymentEntity;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface PaymentJpaRepository
        extends JpaRepository<PaymentEntity, UUID> {

    Optional<PaymentEntity> findByOrderId(UUID orderId);

    Optional<PaymentEntity> findByIdempotencyKey(String key);
}
