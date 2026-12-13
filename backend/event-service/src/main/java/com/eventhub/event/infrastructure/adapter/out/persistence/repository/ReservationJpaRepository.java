package com.eventhub.event.infrastructure.adapter.out.persistence.repository;

import com.eventhub.event.infrastructure.adapter.out.persistence.entity.ReservationJpaEntity;
import com.eventhub.event.domain.model.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;

import java.util.UUID;
import java.util.List;
import java.util.Optional;
import java.time.Instant;

public interface ReservationJpaRepository
        extends JpaRepository<ReservationJpaEntity, UUID> {

    Optional<ReservationJpaEntity> findByOrderIdAndTicketTypeId(
        UUID orderId, UUID ticketTypeId
    );

    List<ReservationJpaEntity> findByOrderId(UUID orderId);

    List<ReservationJpaEntity> findByStatusAndExpiresAtLessThanEqual(
        ReservationStatus status, Instant now
    );

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select e from ReservationJpaEntity e where e.id = :id")
    Optional<ReservationJpaEntity> findByIdForUpdate(
        @Param("id") UUID id
    );
}
