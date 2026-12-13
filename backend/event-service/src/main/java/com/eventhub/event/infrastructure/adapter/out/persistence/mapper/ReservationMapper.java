package com.eventhub.event.infrastructure.adapter.out.persistence.mapper;

import com.eventhub.event.domain.model.Reservation;
import com.eventhub.event.infrastructure.adapter.out.persistence.entity.ReservationJpaEntity;

public final class ReservationMapper {

    private ReservationMapper() {
    }

    public static ReservationJpaEntity toEntity(Reservation domain) {

        ReservationJpaEntity entity = new ReservationJpaEntity();

        entity.setId(domain.id());
        entity.setOrderId(domain.orderId());
        entity.setTicketTypeId(domain.ticketTypeId());
        entity.setQuantity(domain.quantity());
        entity.setUnitPrice(domain.unitPrice());
        entity.setCurrency(domain.currency());
        entity.setStatus(domain.status());
        entity.setExpiresAt(domain.expiresAt());
        entity.setPaymentStartedAt(domain.paymentStartedAt());
        entity.setVersion(domain.version());
        entity.setCreatedAt(domain.createdAt());
        entity.setUpdatedAt(domain.updatedAt());

        return entity;
    }

    public static Reservation toDomain(ReservationJpaEntity entity) {

        return new Reservation(
            entity.getId(),
            entity.getOrderId(),
            entity.getTicketTypeId(),
            entity.getQuantity(),
            entity.getUnitPrice(),
            entity.getCurrency(),
            entity.getStatus(),
            entity.getExpiresAt(),
            entity.getPaymentStartedAt(),
            entity.getVersion(),
            entity.getCreatedAt(),
            entity.getUpdatedAt()
        );
    }
}
