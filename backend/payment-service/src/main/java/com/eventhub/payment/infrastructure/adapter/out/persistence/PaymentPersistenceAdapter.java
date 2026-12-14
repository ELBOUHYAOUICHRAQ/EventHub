package com.eventhub.payment.infrastructure.adapter.out.persistence;

import com.eventhub.payment.application.port.out.PaymentRepositoryPort;
import com.eventhub.payment.domain.model.Payment;
import com.eventhub.payment.infrastructure.adapter.out.persistence.entity.PaymentEntity;
import com.eventhub.payment.infrastructure.adapter.out.persistence.repository.PaymentJpaRepository;

import org.springframework.orm.ObjectOptimisticLockingFailureException;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.util.Optional;
import java.util.UUID;

@Repository
@Transactional
public class PaymentPersistenceAdapter
        implements PaymentRepositoryPort {

    private final PaymentJpaRepository repository;

    public PaymentPersistenceAdapter(
        PaymentJpaRepository repository
    ) {
        this.repository = repository;
    }

    @Override
    public Payment save(Payment payment) {

        var existing = repository.findById(payment.id());

        PaymentEntity entity;

        if (existing.isPresent()) {

            entity = existing.get();

            Payment current = entity.toDomain();

            if (payment.equals(current)) {
                return current;
            }

            if (payment.version() != current.version() + 1) {

                throw new ObjectOptimisticLockingFailureException(
                    PaymentEntity.class,
                    payment.id()
                );
            }

            entity.update(payment);

        } else {

            if (payment.version() != 0) {
                throw new IllegalArgumentException(
                    "New payment must have version zero"
                );
            }

            entity = PaymentEntity.create(payment);
        }

        return repository.saveAndFlush(entity).toDomain();
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<Payment> findById(UUID id) {

        return repository.findById(id)
            .map(PaymentEntity::toDomain);
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<Payment> findByOrderId(UUID orderId) {

        return repository.findByOrderId(orderId)
            .map(PaymentEntity::toDomain);
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<Payment> findByIdempotencyKey(String key) {

        return repository.findByIdempotencyKey(key)
            .map(PaymentEntity::toDomain);
    }
}
