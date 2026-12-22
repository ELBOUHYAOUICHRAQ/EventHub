package com.eventhub.query.infrastructure.adapter.in.web;

import com.eventhub.query.application.port.in.QueryUseCase;
import com.eventhub.query.domain.model.*;
import com.eventhub.query.security.OwnershipSecurity;

import org.springframework.security.access.AccessDeniedException;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/dashboard")
public class DashboardController {

    private final QueryUseCase queries;

    public DashboardController(QueryUseCase queries) {
        this.queries = queries;
    }

    @GetMapping("/summary")
    public DashboardSummary summary() {
        return queries.dashboard();
    }

    @GetMapping("/events")
    public List<EventReadModel> events() {
        return queries.publishedEvents();
    }

    @GetMapping("/attendees/{attendeeId}/orders")
    public List<OrderReadModel> orders(
        @PathVariable UUID attendeeId
    ) {
        OwnershipSecurity.requireOwnerOrAdmin(attendeeId);

        return queries.ordersByAttendee(attendeeId);
    }

    @GetMapping("/orders/{orderId}/payments")
    public List<PaymentReadModel> payments(
        @PathVariable UUID orderId
    ) {
        if (!OwnershipSecurity.isAdmin()) {

            boolean ownsOrder = queries
                .ordersByAttendee(
                    OwnershipSecurity.currentUserId()
                )
                .stream()
                .anyMatch(order ->
                    order.id().equals(orderId)
                );

            if (!ownsOrder) {
                throw new AccessDeniedException(
                    "Access denied"
                );
            }
        }

        return queries.paymentsByOrder(orderId);
    }
}