package com.eventhub.event.infrastructure.adapter.out.persistence.repository;

import com.eventhub.event.infrastructure.adapter.out.persistence.entity.TicketTypeJpaEntity;
import com.eventhub.event.domain.model.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;

import java.util.UUID;
import java.util.List;
import java.util.Optional;
import java.time.Instant;

public interface TicketTypeJpaRepository
        extends JpaRepository<TicketTypeJpaEntity, UUID> {

    List<TicketTypeJpaEntity> findByEventId(UUID eventId);

    boolean existsByEventId(UUID eventId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select e from TicketTypeJpaEntity e where e.id = :id")
    Optional<TicketTypeJpaEntity> findByIdForUpdate(
        @Param("id") UUID id
    );
}
