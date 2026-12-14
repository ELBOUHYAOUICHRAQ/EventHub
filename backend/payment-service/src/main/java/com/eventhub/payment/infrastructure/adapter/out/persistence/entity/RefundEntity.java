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
