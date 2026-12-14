package com.eventhub.booking.infrastructure.adapter.in.web;

import com.eventhub.booking.application.usecase.SagaOrchestrator;
import com.eventhub.booking.domain.model.Order;

import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@RequestMapping("/api/orders")
public class SagaController {

    private final SagaOrchestrator saga;

    public SagaController(SagaOrchestrator saga) {
        this.saga = saga;
    }

    @PostMapping("/{id}/pay")
    public Order pay(@PathVariable UUID id) {

        return saga.start(id);
    }
}