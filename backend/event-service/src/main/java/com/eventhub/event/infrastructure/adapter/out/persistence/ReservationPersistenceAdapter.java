package com.eventhub.event.infrastructure.adapter.out.persistence;

import com.eventhub.event.domain.model.Reservation;
import com.eventhub.event.application.port.out.ReservationRepositoryPort;
import com.eventhub.event.infrastructure.adapter.out.persistence.entity.ReservationJpaEntity;
import com.eventhub.event.infrastructure.adapter.out.persistence.repository.ReservationJpaRepository;
import com.eventhub.event.infrastructure.adapter.out.persistence.mapper.ReservationMapper;

import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import jakarta.persistence.LockModeType;

import org.springframework.stereotype.Repository;

import java.util.UUID;
import java.util.List;
import java.util.Optional;

@Repository
public class ReservationPersistenceAdapter
        implements ReservationRepositoryPort {

    @PersistenceContext
    private EntityManager entityManager;

    private final ReservationJpaRepository repository;

    public ReservationPersistenceAdapter(
            ReservationJpaRepository repository
    ) {
        this.repository = repository;
    }

    @Override
    public Reservation save(Reservation domain) {

        ReservationJpaEntity entity =
                ReservationMapper.toEntity(domain);

        return ReservationMapper.toDomain(
                repository.save(entity)
        );
    }

    @Override
    public Optional<Reservation> findById(UUID id) {

        return repository.findById(id)
                .map(ReservationMapper::toDomain);
    }

    @Override
    public List<Reservation> findAll() {

        return repository.findAll()
                .stream()
                .map(ReservationMapper::toDomain)
                .toList();
    }

    @Override
    public Optional<Reservation> findByIdForUpdate(UUID id) {
        return repository.findByIdForUpdate(id)
            .map(entity -> {
                entityManager.refresh(
                    entity,
                    LockModeType.PESSIMISTIC_WRITE
                );
                return ReservationMapper.toDomain(entity);
            });
    }
}

