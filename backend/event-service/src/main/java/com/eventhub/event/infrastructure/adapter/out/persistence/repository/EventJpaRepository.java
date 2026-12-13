package com.eventhub.event.infrastructure.adapter.out.persistence.repository;

import com.eventhub.event.infrastructure.adapter.out.persistence.entity.EventJpaEntity;
import com.eventhub.event.domain.model.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;

import java.util.UUID;
import java.util.List;
import java.util.Optional;
import java.time.Instant;

public interface EventJpaRepository
        extends JpaRepository<EventJpaEntity, UUID> {

    List<EventJpaEntity> findByOrganizerId(UUID organizerId);

    List<EventJpaEntity> findByStatus(EventStatus status);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select e from EventJpaEntity e where e.id = :id")
    Optional<EventJpaEntity> findByIdForUpdate(
        @Param("id") UUID id
    );
}
