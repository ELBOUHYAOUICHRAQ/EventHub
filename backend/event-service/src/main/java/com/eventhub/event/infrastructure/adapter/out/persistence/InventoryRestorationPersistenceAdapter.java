package com.eventhub.event.infrastructure.adapter.out.persistence;

import com.eventhub.event.domain.model.InventoryRestoration;
import com.eventhub.event.application.port.out.InventoryRestorationRepositoryPort;
import com.eventhub.event.infrastructure.adapter.out.persistence.entity.InventoryRestorationJpaEntity;
import com.eventhub.event.infrastructure.adapter.out.persistence.repository.InventoryRestorationJpaRepository;
import com.eventhub.event.infrastructure.adapter.out.persistence.mapper.InventoryRestorationMapper;

import org.springframework.stereotype.Repository;

import java.util.UUID;
import java.util.List;
import java.util.Optional;

@Repository
public class InventoryRestorationPersistenceAdapter
        implements InventoryRestorationRepositoryPort {

    private final InventoryRestorationJpaRepository repository;

    public InventoryRestorationPersistenceAdapter(
            InventoryRestorationJpaRepository repository
    ) {
        this.repository = repository;
    }

    @Override
    public InventoryRestoration save(InventoryRestoration domain) {

        InventoryRestorationJpaEntity entity =
                InventoryRestorationMapper.toEntity(domain);

        return InventoryRestorationMapper.toDomain(
                repository.save(entity)
        );
    }

    @Override
    public Optional<InventoryRestoration> findById(UUID id) {

        return repository.findById(id)
                .map(InventoryRestorationMapper::toDomain);
    }

    @Override
    public List<InventoryRestoration> findAll() {

        return repository.findAll()
                .stream()
                .map(InventoryRestorationMapper::toDomain)
                .toList();
    }


}
