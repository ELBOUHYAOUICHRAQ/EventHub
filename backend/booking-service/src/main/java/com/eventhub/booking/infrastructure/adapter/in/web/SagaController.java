package com.eventhub.booking.infrastructure.adapter.in.web;

import com.eventhub.booking.application.usecase.SagaOrchestrator;
import com.eventhub.booking.application.port.in.BookingUseCase;
import com.eventhub.booking.domain.model.Order;
import com.eventhub.booking.security.OwnershipSecurity;

import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@RequestMapping("/api/orders")
public class SagaController {

    private final SagaOrchestrator saga;
    private final BookingUseCase booking;

    public SagaController(
        SagaOrchestrator saga,
        BookingUseCase booking
    ) {
        this.saga = saga;
        this.booking = booking;
    }

    @PostMapping("/{id}/pay")
    public Order pay(@PathVariable UUID id) {

        Order order = booking.get(id);

        OwnershipSecurity.requireOwner(
            order.getAttendeeId()
        );

        return saga.start(id);
    }
}