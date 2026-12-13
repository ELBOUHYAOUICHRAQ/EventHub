package com.eventhub.event.infrastructure.adapter.out.persistence;

import com.eventhub.event.domain.model.TicketType;
import com.eventhub.event.application.port.out.TicketTypeRepositoryPort;
import com.eventhub.event.infrastructure.adapter.out.persistence.entity.TicketTypeJpaEntity;
import com.eventhub.event.infrastructure.adapter.out.persistence.repository.TicketTypeJpaRepository;
import com.eventhub.event.infrastructure.adapter.out.persistence.mapper.TicketTypeMapper;

import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import jakarta.persistence.LockModeType;

import org.springframework.stereotype.Repository;

import java.util.UUID;
import java.util.List;
import java.util.Optional;

@Repository
public class TicketTypePersistenceAdapter
        implements TicketTypeRepositoryPort {

    @PersistenceContext
    private EntityManager entityManager;

    private final TicketTypeJpaRepository repository;

    public TicketTypePersistenceAdapter(
            TicketTypeJpaRepository repository
    ) {
        this.repository = repository;
    }

    @Override
    public TicketType save(TicketType domain) {

        TicketTypeJpaEntity entity =
                TicketTypeMapper.toEntity(domain);

        return TicketTypeMapper.toDomain(
                repository.save(entity)
        );
    }

    @Override
    public Optional<TicketType> findById(UUID id) {

        return repository.findById(id)
                .map(TicketTypeMapper::toDomain);
    }

    @Override
    public List<TicketType> findAll() {

        return repository.findAll()
                .stream()
                .map(TicketTypeMapper::toDomain)
                .toList();
    }

    @Override
    public Optional<TicketType> findByIdForUpdate(UUID id) {
        return repository.findByIdForUpdate(id)
            .map(entity -> {
                entityManager.refresh(
                    entity,
                    LockModeType.PESSIMISTIC_WRITE
                );
                return TicketTypeMapper.toDomain(entity);
            });
    }
}

