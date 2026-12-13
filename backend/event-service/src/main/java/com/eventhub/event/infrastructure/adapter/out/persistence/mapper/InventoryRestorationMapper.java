package com.eventhub.event.infrastructure.adapter.out.persistence.mapper;

import com.eventhub.event.domain.model.InventoryRestoration;
import com.eventhub.event.infrastructure.adapter.out.persistence.entity.InventoryRestorationJpaEntity;

public final class InventoryRestorationMapper {

    private InventoryRestorationMapper() {
    }

    public static InventoryRestorationJpaEntity toEntity(InventoryRestoration domain) {

        InventoryRestorationJpaEntity entity = new InventoryRestorationJpaEntity();

        entity.setId(domain.id());
        entity.setCancellationId(domain.cancellationId());
        entity.setOrderId(domain.orderId());
        entity.setTicketTypeId(domain.ticketTypeId());
        entity.setQuantity(domain.quantity());
        entity.setCreatedAt(domain.createdAt());

        return entity;
    }

    public static InventoryRestoration toDomain(InventoryRestorationJpaEntity entity) {

        return new InventoryRestoration(
            entity.getId(),
            entity.getCancellationId(),
            entity.getOrderId(),
            entity.getTicketTypeId(),
            entity.getQuantity(),
            entity.getCreatedAt()
        );
    }
}
