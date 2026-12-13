
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/booking-service/src/main/java/com/eventhub/booking"

function New-JavaFile {
    param(
        [string]$Path,
        [string]$Content
    )

    $fullPath = Join-Path $base $Path

    if (Test-Path $fullPath) {
        Write-Host "Already exists: $Path" -ForegroundColor Yellow
        return
    }

    New-Item -ItemType Directory `
        -Path (Split-Path $fullPath) `
        -Force | Out-Null

    Set-Content -Path $fullPath `
        -Value $Content -Encoding ASCII

    Write-Host "Created: $Path" -ForegroundColor Green
}

# 1. ResourceNotFoundException

New-JavaFile "domain/exception/ResourceNotFoundException.java" @'
package com.eventhub.booking.domain.exception;

public class ResourceNotFoundException extends DomainException {

    public ResourceNotFoundException(String message) {
        super(message);
    }
}
'@

# 2. CreateOrderCommand

New-JavaFile "application/port/in/CreateOrderCommand.java" @'
package com.eventhub.booking.application.port.in;

import java.util.List;
import java.util.UUID;

public record CreateOrderCommand(
    UUID attendeeId,
    UUID eventId,
    List<Item> items
) {

    public record Item(
        UUID ticketTypeId,
        int quantity
    ) {}
}
'@

# 3. BookingUseCase

New-JavaFile "application/port/in/BookingUseCase.java" @'
package com.eventhub.booking.application.port.in;

import com.eventhub.booking.domain.model.Order;
import com.eventhub.booking.domain.event.DomainEvent;

import java.util.List;
import java.util.UUID;

public interface BookingUseCase {

    Order create(CreateOrderCommand command);

    Order get(UUID id);

    List<DomainEvent> history(UUID id);
}
'@

# 4. BookingApplicationService

New-JavaFile "application/usecase/BookingApplicationService.java" @'
package com.eventhub.booking.application.usecase;

import com.eventhub.booking.application.port.in.*;
import com.eventhub.booking.application.port.out.*;
import com.eventhub.booking.domain.model.*;
import com.eventhub.booking.domain.event.DomainEvent;
import com.eventhub.booking.domain.exception.*;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

@Service
@Transactional
public class BookingApplicationService
        implements BookingUseCase {

    private final OrderRepositoryPort orders;
    private final EventStorePort eventStore;

    public BookingApplicationService(
        OrderRepositoryPort orders,
        EventStorePort eventStore
    ) {
        this.orders = orders;
        this.eventStore = eventStore;
    }

    @Override
    public Order create(CreateOrderCommand command) {

        if (command == null ||
            command.attendeeId() == null ||
            command.eventId() == null ||
            command.items() == null ||
            command.items().isEmpty()) {

            throw new DomainException(
                "Invalid order request"
            );
        }

        for (var item : command.items()) {

            if (item == null ||
                item.ticketTypeId() == null ||
                item.quantity() <= 0) {

                throw new DomainException(
                    "Invalid order item"
                );
            }
        }

        List<OrderItem> items = command.items()
            .stream()
            .map(item -> new OrderItem(
                item.ticketTypeId(),
                null,
                item.quantity(),
                null
            ))
            .toList();

        Order order = Order.create(
            command.attendeeId(),
            command.eventId(),
            items,
            Instant.now()
        );

        orders.save(order);

        return order;
    }

    @Override
    @Transactional(readOnly = true)
    public Order get(UUID id) {

        return orders.findById(id)
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Order not found: " + id
                )
            );
    }

    @Override
    @Transactional(readOnly = true)
    public List<DomainEvent> history(UUID id) {

        List<DomainEvent> history =
            eventStore.load(id, "ORDER");

        if (history.isEmpty()) {

            throw new ResourceNotFoundException(
                "Order history not found"
            );
        }

        return history;
    }
}
'@

# 5. OrderResponse DTO

New-JavaFile "infrastructure/adapter/in/web/dto/OrderResponse.java" @'
package com.eventhub.booking.infrastructure.adapter.in.web.dto;

import com.eventhub.booking.domain.model.*;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record OrderResponse(
    UUID id,
    UUID attendeeId,
    UUID eventId,
    List<OrderItem> items,
    BigDecimal totalAmount,
    String currency,
    OrderStatus status,
    UUID paymentId,
    Instant reservationExpiresAt,
    Instant createdAt,
    long version
) {

    public static OrderResponse from(Order order) {

        return new OrderResponse(
            order.getId(),
            order.getAttendeeId(),
            order.getEventId(),
            order.getItems(),
            order.getTotalAmount(),
            order.getCurrency(),
            order.getStatus(),
            order.getPaymentId(),
            order.getReservationExpiresAt(),
            order.getCreatedAt(),
            order.getVersion()
        );
    }
}
'@

# 6. BookingController

New-JavaFile "infrastructure/adapter/in/web/BookingController.java" @'
package com.eventhub.booking.infrastructure.adapter.in.web;

import com.eventhub.booking.application.port.in.*;
import com.eventhub.booking.infrastructure.adapter.in.web.dto.OrderResponse;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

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
            useCase.get(id)
        );
    }
}
'@

# 7. OrderHistoryController

New-JavaFile "infrastructure/adapter/in/web/OrderHistoryController.java" @'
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
'@

# 8. GlobalExceptionHandler

New-JavaFile "infrastructure/adapter/in/web/GlobalExceptionHandler.java" @'
package com.eventhub.booking.infrastructure.adapter.in.web;

import com.eventhub.booking.domain.exception.*;

import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;

import java.time.Instant;
import java.util.Map;

@RestControllerAdvice
public class GlobalExceptionHandler {

    @ExceptionHandler(ResourceNotFoundException.class)
    public ResponseEntity<Map<String, Object>> notFound(
        ResourceNotFoundException exception
    ) {

        return error(
            HttpStatus.NOT_FOUND,
            exception.getMessage()
        );
    }

    @ExceptionHandler({
        InvalidStateException.class,
        ConcurrencyException.class
    })
    public ResponseEntity<Map<String, Object>> conflict(
        DomainException exception
    ) {

        return error(
            HttpStatus.CONFLICT,
            exception.getMessage()
        );
    }

    @ExceptionHandler(DomainException.class)
    public ResponseEntity<Map<String, Object>> badRequest(
        DomainException exception
    ) {

        return error(
            HttpStatus.BAD_REQUEST,
            exception.getMessage()
        );
    }

    private ResponseEntity<Map<String, Object>> error(
        HttpStatus status,
        String message
    ) {

        return ResponseEntity.status(status).body(
            Map.of(
                "timestamp", Instant.now().toString(),
                "status", status.value(),
                "error", status.getReasonPhrase(),
                "message", message
            )
        );
    }
}
'@

Write-Host ""
Write-Host "========================================"
Write-Host "Booking API generated successfully" `
    -ForegroundColor Green
Write-Host "========================================"
