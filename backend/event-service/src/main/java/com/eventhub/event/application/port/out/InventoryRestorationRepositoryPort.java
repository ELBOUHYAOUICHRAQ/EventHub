package com.eventhub.event.application.port.out;

import com.eventhub.event.domain.model.InventoryRestoration;

import java.util.UUID;
import java.util.List;
import java.util.Optional;

public interface InventoryRestorationRepositoryPort {

    InventoryRestoration save(InventoryRestoration domain);

    Optional<InventoryRestoration> findById(UUID id);

    List<InventoryRestoration> findAll();


}
