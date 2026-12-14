package com.eventhub.payment.infrastructure.adapter.out.persistence;

import com.eventhub.payment.application.port.out.RefundRepositoryPort;
import com.eventhub.payment.domain.model.Refund;
import com.eventhub.payment.infrastructure.adapter.out.persistence.entity.RefundEntity;
import com.eventhub.payment.infrastructure.adapter.out.persistence.repository.RefundJpaRepository;

import org.springframework.orm.ObjectOptimisticLockingFailureException;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.util.Optional;
import java.util.UUID;

@Repository
@Transactional
public class RefundPersistenceAdapter
        implements RefundRepositoryPort {

    private final RefundJpaRepository repository;

    public RefundPersistenceAdapter(
        RefundJpaRepository repository
    ) {
        this.repository = repository;
    }

    @Override
    public Refund save(Refund refund) {

        var existing = repository.findById(refund.id());

        RefundEntity entity;

        if (existing.isPresent()) {

            entity = existing.get();

            Refund current = entity.toDomain();

            if (refund.equals(current)) {
                return current;
            }

            if (refund.version() != current.version() + 1) {

                throw new ObjectOptimisticLockingFailureException(
                    RefundEntity.class,
                    refund.id()
                );
            }

            entity.update(refund);

        } else {

            if (refund.version() != 0) {
                throw new IllegalArgumentException(
                    "New refund must have version zero"
                );
            }

            entity = RefundEntity.create(refund);
        }

        return repository.saveAndFlush(entity).toDomain();
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<Refund> findById(UUID id) {

        return repository.findById(id)
            .map(RefundEntity::toDomain);
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<Refund> findByPaymentId(UUID paymentId) {

        return repository.findByPaymentId(paymentId)
            .map(RefundEntity::toDomain);
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<Refund> findByIdempotencyKey(String key) {

        return repository.findByIdempotencyKey(key)
            .map(RefundEntity::toDomain);
    }
}
