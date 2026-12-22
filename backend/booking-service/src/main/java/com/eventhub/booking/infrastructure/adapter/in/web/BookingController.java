package com.eventhub.booking.infrastructure.adapter.in.web;

import com.eventhub.booking.application.port.in.*;
import com.eventhub.booking.infrastructure.adapter.in.web.dto.OrderResponse;
import com.eventhub.booking.security.OwnershipSecurity;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@RequestMapping("/api/orders")
public class BookingController {

    private final BookingUseCase useCase;

    public BookingController(BookingUseCase useCase) {
        this.useCase = useCase;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public OrderResponse create(
        @RequestBody CreateOrderCommand command
    ) {
        var secureCommand = new CreateOrderCommand(
            OwnershipSecurity.currentUserId(),
            command.eventId(),
            command.items()
        );

        return OrderResponse.from(
            useCase.create(secureCommand)
        );
    }

    @GetMapping("/{id}")
    public OrderResponse get(@PathVariable UUID id) {

        var order = useCase.get(id);

        OwnershipSecurity.requireOwnerOrAdmin(
            order.getAttendeeId()
        );

        return OrderResponse.from(order);
    }
}