package com.eventhub.event.infrastructure.adapter.out.persistence;

import com.eventhub.event.domain.model.Event;
import com.eventhub.event.application.port.out.EventRepositoryPort;
import com.eventhub.event.infrastructure.adapter.out.persistence.entity.EventJpaEntity;
import com.eventhub.event.infrastructure.adapter.out.persistence.repository.EventJpaRepository;
import com.eventhub.event.infrastructure.adapter.out.persistence.mapper.EventMapper;

import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import jakarta.persistence.LockModeType;

import org.springframework.stereotype.Repository;

import java.util.UUID;
import java.util.List;
import java.util.Optional;

@Repository
public class EventPersistenceAdapter
        implements EventRepositoryPort {

    @PersistenceContext
    private EntityManager entityManager;

    private final EventJpaRepository repository;

    public EventPersistenceAdapter(
            EventJpaRepository repository
    ) {
        this.repository = repository;
    }

    @Override
    public Event save(Event domain) {

        EventJpaEntity entity =
                EventMapper.toEntity(domain);

        return EventMapper.toDomain(
                repository.save(entity)
        );
    }

    @Override
    public Optional<Event> findById(UUID id) {

        return repository.findById(id)
                .map(EventMapper::toDomain);
    }

    @Override
    public List<Event> findAll() {

        return repository.findAll()
                .stream()
                .map(EventMapper::toDomain)
                .toList();
    }

    @Override
    public Optional<Event> findByIdForUpdate(UUID id) {
        return repository.findByIdForUpdate(id)
            .map(entity -> {
                entityManager.refresh(
                    entity,
                    LockModeType.PESSIMISTIC_WRITE
                );
                return EventMapper.toDomain(entity);
            });
    }
}

