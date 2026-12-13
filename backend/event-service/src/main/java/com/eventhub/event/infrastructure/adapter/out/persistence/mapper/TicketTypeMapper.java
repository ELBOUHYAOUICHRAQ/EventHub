package com.eventhub.event.infrastructure.adapter.out.persistence.mapper;

import com.eventhub.event.domain.model.TicketType;
import com.eventhub.event.infrastructure.adapter.out.persistence.entity.TicketTypeJpaEntity;

public final class TicketTypeMapper {

    private TicketTypeMapper() {
    }

    public static TicketTypeJpaEntity toEntity(TicketType domain) {

        TicketTypeJpaEntity entity = new TicketTypeJpaEntity();

        entity.setId(domain.id());
        entity.setEventId(domain.eventId());
        entity.setName(domain.name());
        entity.setPrice(domain.price());
        entity.setCapacity(domain.capacity());
        entity.setAvailableQuantity(domain.availableQuantity());
        entity.setReservedQuantity(domain.reservedQuantity());
        entity.setSoldQuantity(domain.soldQuantity());
        entity.setVersion(domain.version());
        entity.setCreatedAt(domain.createdAt());
        entity.setUpdatedAt(domain.updatedAt());

        return entity;
    }

    public static TicketType toDomain(TicketTypeJpaEntity entity) {

        return new TicketType(
            entity.getId(),
            entity.getEventId(),
            entity.getName(),
            entity.getPrice(),
            entity.getCapacity(),
            entity.getAvailableQuantity(),
            entity.getReservedQuantity(),
            entity.getSoldQuantity(),
            entity.getVersion(),
            entity.getCreatedAt(),
            entity.getUpdatedAt()
        );
    }
}
