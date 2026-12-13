package com.eventhub.booking.infrastructure.adapter.in.web;

import com.eventhub.booking.application.port.in.BookingUseCase;
import com.eventhub.booking.domain.event.DomainEvent;

import org.springframework.context.annotation.Profile;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@Profile("local-test")
@RequestMapping("/api/orders")
public class OrderHistoryController {

    private final BookingUseCase useCase;

    public OrderHistoryController(
        BookingUseCase useCase
    ) {
        this.useCase = useCase;
    }

    @GetMapping("/{id}/history")
    public List<Map<String, Object>> history(
        @PathVariable UUID id
    ) {

        List<DomainEvent> events =
            useCase.history(id);

        return java.util.stream.IntStream
            .range(0, events.size())
            .mapToObj(i -> Map.<String, Object>of(
                "version", i + 1,
                "eventType", events.get(i).eventType(),
                "payload", events.get(i)
            ))
            .toList();
    }
}
