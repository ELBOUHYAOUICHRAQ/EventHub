package com.eventhub.event.infrastructure.adapter.in.web;

import com.eventhub.event.application.port.in.*;
import com.eventhub.event.domain.model.Reservation;

import org.springframework.context.annotation.Profile;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@Profile("local-test")
@RequestMapping("/api/events/reservations")
public class ReservationController {

    private final ReservationUseCase useCase;

    public ReservationController(
            ReservationUseCase useCase) {
        this.useCase = useCase;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public Reservation reserve(
            @RequestBody ReserveSeatsCommand command) {

        return useCase.reserve(command);
    }

    @GetMapping("/{id}")
    public Reservation get(@PathVariable UUID id) {
        return useCase.get(id);
    }

    @PostMapping("/{id}/start-payment")
    public Reservation startPayment(
            @PathVariable UUID id) {

        return useCase.startPayment(id);
    }

    @PostMapping("/{id}/confirm")
    public Reservation confirm(@PathVariable UUID id) {
        return useCase.confirm(id);
    }

    @PostMapping("/{id}/release")
    public Reservation release(@PathVariable UUID id) {
        return useCase.release(id, true);
    }
}
