package com.eventhub.booking.infrastructure.adapter.in.web;

import com.eventhub.booking.application.port.in.*;
import com.eventhub.booking.infrastructure.adapter.in.web.dto.OrderResponse;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;
import com.eventhub.booking.security.OwnershipSecurity;

@RestController
@RequestMapping("/api/orders")
public class BookingController {

    private final BookingUseCase useCase;

    public BookingController(
        BookingUseCase useCase
    ) {
        this.useCase = useCase;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public OrderResponse create(
        @RequestBody CreateOrderCommand command
    ) {

        return OrderResponse.from(
            useCase.create(command)
        );
    }

    @GetMapping("/{id}")
    public OrderResponse get(
        @PathVariable UUID id
    ) {

        return OrderResponse.from(
            order
        );
    }
}
