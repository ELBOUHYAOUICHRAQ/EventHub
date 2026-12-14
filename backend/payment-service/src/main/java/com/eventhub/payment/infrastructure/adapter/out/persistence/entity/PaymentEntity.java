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
