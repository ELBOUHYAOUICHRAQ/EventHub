
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/payment-service/src/main/java/com/eventhub/payment"

function New-JavaFile {
    param(
        [string]$Path,
        [string]$Content
    )

    $fullPath = Join-Path $base $Path

    if (Test-Path $fullPath) {
        Write-Host "Already exists: $Path" `
            -ForegroundColor Yellow
        return
    }

    New-Item -ItemType Directory `
        -Path (Split-Path $fullPath) `
        -Force | Out-Null

    Set-Content -Path $fullPath `
        -Value $Content -Encoding ASCII

    Write-Host "Created: $Path" `
        -ForegroundColor Green
}

# ==========================================
# 1. Payment JPA Entity
# ==========================================

New-JavaFile "infrastructure/adapter/out/persistence/entity/PaymentEntity.java" @'
package com.eventhub.payment.infrastructure.adapter.out.persistence.entity;

import com.eventhub.payment.domain.model.Payment;
import com.eventhub.payment.domain.model.PaymentStatus;

import jakarta.persistence.*;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "payments")
public class PaymentEntity {

    @Id
    private UUID id;

    @Column(name = "order_id", nullable = false, unique = true)
    private UUID orderId;

    @Column(nullable = false, precision = 19, scale = 2)
    private BigDecimal amount;

    @Column(nullable = false, length = 3)
    private String currency;

    @Column(name = "idempotency_key", nullable = false, unique = true)
    private String idempotencyKey;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 30)
    private PaymentStatus status;

    @Column(name = "provider_reference")
    private String providerReference;

    @Column(name = "failure_reason", columnDefinition = "TEXT")
    private String failureReason;

    @Version
    private Long version;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected PaymentEntity() {}

    public static PaymentEntity create(Payment payment) {

        PaymentEntity entity = new PaymentEntity();

        entity.id = payment.id();
        entity.orderId = payment.orderId();
        entity.amount = payment.amount();
        entity.currency = payment.currency();
        entity.idempotencyKey = payment.idempotencyKey();
        entity.createdAt = payment.createdAt();

        entity.update(payment);

        return entity;
    }

    public void update(Payment payment) {

        this.status = payment.status();
        this.providerReference = payment.providerReference();
        this.failureReason = payment.failureReason();
        this.updatedAt = payment.updatedAt();
    }

    public Payment toDomain() {

        return new Payment(
            id,
            orderId,
            amount,
            currency,
            idempotencyKey,
            status,
            providerReference,
            failureReason,
            version == null ? 0 : version,
            createdAt,
            updatedAt
        );
    }
}
'@

# ==========================================
# 2. Refund JPA Entity
# ==========================================

New-JavaFile "infrastructure/adapter/out/persistence/entity/RefundEntity.java" @'
package com.eventhub.payment.infrastructure.adapter.out.persistence.entity;

import com.eventhub.payment.domain.model.Refund;
import com.eventhub.payment.domain.model.RefundStatus;

import jakarta.persistence.*;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "refunds")
public class RefundEntity {

    @Id
    private UUID id;

    @Column(name = "payment_id", nullable = false, unique = true)
    private UUID paymentId;

    @Column(name = "order_id", nullable = false)
    private UUID orderId;

    @Column(nullable = false, precision = 19, scale = 2)
    private BigDecimal amount;

    @Column(name = "idempotency_key", nullable = false, unique = true)
    private String idempotencyKey;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 30)
    private RefundStatus status;

    @Column(name = "provider_reference")
    private String providerReference;

    @Column(columnDefinition = "TEXT")
    private String reason;

    @Version
    private Long version;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected RefundEntity() {}

    public static RefundEntity create(Refund refund) {

        RefundEntity entity = new RefundEntity();

        entity.id = refund.id();
        entity.paymentId = refund.paymentId();
        entity.orderId = refund.orderId();
        entity.amount = refund.amount();
        entity.idempotencyKey = refund.idempotencyKey();
        entity.reason = refund.reason();
        entity.createdAt = refund.createdAt();

        entity.update(refund);

        return entity;
    }

    public void update(Refund refund) {

        this.status = refund.status();
        this.providerReference = refund.providerReference();
        this.updatedAt = refund.updatedAt();
    }

    public Refund toDomain() {

        return new Refund(
            id,
            paymentId,
            orderId,
            amount,
            idempotencyKey,
            status,
            providerReference,
            reason,
            version == null ? 0 : version,
            createdAt,
            updatedAt
        );
    }
}
'@

# ==========================================
# 3. Payment JPA Repository
# ==========================================

New-JavaFile "infrastructure/adapter/out/persistence/repository/PaymentJpaRepository.java" @'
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
'@

# ==========================================
# 4. Refund JPA Repository
# ==========================================

New-JavaFile "infrastructure/adapter/out/persistence/repository/RefundJpaRepository.java" @'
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
'@

# ==========================================
# 5. Refund Repository Output Port
# ==========================================

New-JavaFile "application/port/out/RefundRepositoryPort.java" @'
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
'@

# ==========================================
# 6. Payment Persistence Adapter
# ==========================================

New-JavaFile "infrastructure/adapter/out/persistence/PaymentPersistenceAdapter.java" @'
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
'@

# ==========================================
# 7. Refund Persistence Adapter
# ==========================================

New-JavaFile "infrastructure/adapter/out/persistence/RefundPersistenceAdapter.java" @'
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
'@

Write-Host ""
Write-Host "========================================"
Write-Host "Payment persistence generated successfully" `
    -ForegroundColor Green
Write-Host "========================================"
