package com.eventhub.event.infrastructure.adapter.out.persistence.mapper;

import com.eventhub.event.domain.model.Event;
import com.eventhub.event.infrastructure.adapter.out.persistence.entity.EventJpaEntity;

public final class EventMapper {

    private EventMapper() {
    }

    public static EventJpaEntity toEntity(Event domain) {

        EventJpaEntity entity = new EventJpaEntity();

        entity.setId(domain.id());
        entity.setOrganizerId(domain.organizerId());
        entity.setTitle(domain.title());
        entity.setDescription(domain.description());
        entity.setCity(domain.city());
        entity.setVenue(domain.venue());
        entity.setCategory(domain.category());
        entity.setStartDate(domain.startDate());
        entity.setEndDate(domain.endDate());
        entity.setStatus(domain.status());
        entity.setVersion(domain.version());
        entity.setCreatedAt(domain.createdAt());
        entity.setUpdatedAt(domain.updatedAt());

        return entity;
    }

    public static Event toDomain(EventJpaEntity entity) {

        return new Event(
            entity.getId(),
            entity.getOrganizerId(),
            entity.getTitle(),
            entity.getDescription(),
            entity.getCity(),
            entity.getVenue(),
            entity.getCategory(),
            entity.getStartDate(),
            entity.getEndDate(),
            entity.getStatus(),
            entity.getVersion(),
            entity.getCreatedAt(),
            entity.getUpdatedAt()
        );
    }
}
