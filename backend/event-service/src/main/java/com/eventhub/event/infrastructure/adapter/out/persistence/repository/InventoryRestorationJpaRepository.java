package com.eventhub.event.infrastructure.adapter.out.persistence.repository;

import com.eventhub.event.infrastructure.adapter.out.persistence.entity.InventoryRestorationJpaEntity;
import com.eventhub.event.domain.model.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;

import java.util.UUID;
import java.util.List;
import java.util.Optional;
import java.time.Instant;

public interface InventoryRestorationJpaRepository
        extends JpaRepository<InventoryRestorationJpaEntity, UUID> {

    boolean existsByCancellationIdAndTicketTypeId(
        UUID cancellationId, UUID ticketTypeId
    );


}
