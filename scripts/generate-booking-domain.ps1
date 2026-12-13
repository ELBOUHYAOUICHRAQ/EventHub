
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/booking-service/src/main/java/com/eventhub/booking/domain"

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

# 1. OrderStatus

New-JavaFile "model/OrderStatus.java" @'
package com.eventhub.booking.domain.model;

public enum OrderStatus {
    PENDING,
    RESERVED,
    PAYMENT_PENDING,
    PAYMENT_UNKNOWN,
    CONFIRMED,
    FAILED,
    EXPIRED,
    CANCELLATION_PENDING,
    CANCELLED,
    REFUND_PENDING,
    REFUNDED
}
'@

# 2. TicketStatus

New-JavaFile "model/TicketStatus.java" @'
package com.eventhub.booking.domain.model;

public enum TicketStatus {
    ISSUED,
    CHECKED_IN,
    CANCELLED
}
'@

# 3. DocumentStatus

New-JavaFile "model/DocumentStatus.java" @'
package com.eventhub.booking.domain.model;

public enum DocumentStatus {
    PENDING,
    GENERATED,
    FAILED
}
'@

# 4. DomainException

New-JavaFile "exception/DomainException.java" @'
package com.eventhub.booking.domain.exception;

public class DomainException extends RuntimeException {

    public DomainException(String message) {
        super(message);
    }
}
'@

# 5. InvalidStateException

New-JavaFile "exception/InvalidStateException.java" @'
package com.eventhub.booking.domain.exception;

public class InvalidStateException extends DomainException {

    public InvalidStateException(String message) {
        super(message);
    }
}
'@

# 6. OrderItem

New-JavaFile "model/OrderItem.java" @'
package com.eventhub.booking.domain.model;

import com.eventhub.booking.domain.exception.DomainException;

import java.math.BigDecimal;
import java.util.Objects;
import java.util.UUID;

public record OrderItem(
    UUID ticketTypeId,
    UUID reservationId,
    int quantity,
    BigDecimal unitPrice
) {

    public OrderItem {
        Objects.requireNonNull(ticketTypeId);

        if (quantity <= 0) {
            throw new DomainException(
                "Quantity must be positive"
            );
        }

        if (unitPrice != null && unitPrice.signum() < 0) {
            throw new DomainException(
                "Price cannot be negative"
            );
        }
    }

    public BigDecimal totalAmount() {

        if (unitPrice == null) {
            throw new DomainException(
                "Price has not been accepted yet"
            );
        }

        return unitPrice.multiply(
            BigDecimal.valueOf(quantity)
        );
    }
}
'@

# 7. DomainEvent

New-JavaFile "event/DomainEvent.java" @'
package com.eventhub.booking.domain.event;

import java.time.Instant;
import java.util.UUID;

public interface DomainEvent {

    UUID aggregateId();

    Instant occurredAt();

    default String eventType() {
        return getClass().getSimpleName();
    }
}
'@

# 8. OrderEvents

New-JavaFile "event/OrderEvents.java" @'
package com.eventhub.booking.domain.event;

import com.eventhub.booking.domain.model.OrderItem;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class OrderEvents {

    private OrderEvents() {}

    public record OrderCreated(
        UUID aggregateId,
        UUID attendeeId,
        UUID eventId,
        List<OrderItem> items,
        Instant occurredAt
    ) implements DomainEvent {

        public OrderCreated {
            items = List.copyOf(items);
        }
    }

    public record SeatsReserved(
        UUID aggregateId,
        List<OrderItem> items,
        Instant expiresAt,
        Instant occurredAt
    ) implements DomainEvent {

        public SeatsReserved {
            items = List.copyOf(items);
        }
    }

    public record OrderPaymentStarted(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record PaymentOutcomeUnknown(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record PaymentSucceeded(
        UUID aggregateId,
        UUID paymentId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record OrderConfirmed(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record OrderFailed(
        UUID aggregateId,
        String reason,
        Instant occurredAt
    ) implements DomainEvent {}

    public record OrderExpired(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record CancellationRequested(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record OrderCancelled(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record RefundRequested(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record OrderRefunded(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}
}
'@

# 9. Order Aggregate

New-JavaFile "model/Order.java" @'
package com.eventhub.booking.domain.model;

import com.eventhub.booking.domain.event.DomainEvent;
import com.eventhub.booking.domain.event.OrderEvents.*;
import com.eventhub.booking.domain.exception.*;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.*;

public class Order {

    private UUID id;
    private UUID attendeeId;
    private UUID eventId;

    private List<OrderItem> items = List.of();

    private BigDecimal totalAmount = BigDecimal.ZERO;
    private String currency = "MAD";

    private OrderStatus status;
    private UUID paymentId;

    private Instant reservationExpiresAt;
    private Instant createdAt;

    private long version;

    private final List<DomainEvent> pendingEvents =
        new ArrayList<>();

    private Order() {}

    public static Order create(
        UUID attendeeId,
        UUID eventId,
        List<OrderItem> items,
        Instant now
    ) {

        Objects.requireNonNull(attendeeId);
        Objects.requireNonNull(eventId);

        if (items == null || items.isEmpty()) {
            throw new DomainException(
                "Order must contain at least one item"
            );
        }

        Set<UUID> ticketTypes = new HashSet<>();

        for (OrderItem item : items) {

            if (!ticketTypes.add(item.ticketTypeId())) {
                throw new DomainException(
                    "Duplicate ticket type"
                );
            }

            if (item.reservationId() != null ||
                item.unitPrice() != null) {

                throw new DomainException(
                    "Reservation and price must come from Event Service"
                );
            }
        }

        Order order = new Order();

        order.raise(new OrderCreated(
            UUID.randomUUID(),
            attendeeId,
            eventId,
            items,
            now
        ));

        return order;
    }

    public void reserve(
        List<OrderItem> acceptedItems,
        Instant expiresAt,
        Instant now
    ) {

        requireStatus(OrderStatus.PENDING);

        if (acceptedItems == null ||
            acceptedItems.size() != items.size() ||
            expiresAt == null ||
            !expiresAt.isAfter(now)) {

            throw new DomainException(
                "Invalid reservation response"
            );
        }

        Map<UUID, Integer> requested = new HashMap<>();

        for (OrderItem item : items) {
            requested.put(
                item.ticketTypeId(),
                item.quantity()
            );
        }

        Set<UUID> seen = new HashSet<>();

        for (OrderItem item : acceptedItems) {

            if (!seen.add(item.ticketTypeId()) ||
                !Objects.equals(
                    requested.get(item.ticketTypeId()),
                    item.quantity()
                ) ||
                item.reservationId() == null ||
                item.unitPrice() == null) {

                throw new DomainException(
                    "Reservation does not match order"
                );
            }
        }

        raise(new SeatsReserved(
            id, acceptedItems, expiresAt, now
        ));
    }

    public void startPayment(Instant now) {

        requireStatus(OrderStatus.RESERVED);

        if (!now.isBefore(reservationExpiresAt)) {
            throw new InvalidStateException(
                "Reservation has expired"
            );
        }

        raise(new OrderPaymentStarted(id, now));
    }

    public void markPaymentUnknown(Instant now) {

        requireStatus(OrderStatus.PAYMENT_PENDING);

        if (paymentId != null) {
            throw new InvalidStateException(
                "Payment already succeeded"
            );
        }

        raise(new PaymentOutcomeUnknown(id, now));
    }

    public void paymentSucceeded(
        UUID paymentId,
        Instant now
    ) {

        Objects.requireNonNull(paymentId);

        if (this.paymentId != null) {

            if (this.paymentId.equals(paymentId)) {
                return;
            }

            throw new InvalidStateException(
                "Conflicting payment identifier"
            );
        }

        requirePaymentState();

        raise(new PaymentSucceeded(
            id, paymentId, now
        ));
    }

    public void confirm(
        boolean inventoryConfirmed,
        Instant now
    ) {

        if (status == OrderStatus.CONFIRMED) {
            return;
        }

        requirePaymentState();

        if (paymentId == null || !inventoryConfirmed) {
            throw new InvalidStateException(
                "Payment and inventory must be confirmed"
            );
        }

        raise(new OrderConfirmed(id, now));
    }

    public void fail(
        String reason,
        boolean safeCompensation,
        Instant now
    ) {

        if (status == OrderStatus.FAILED) {
            return;
        }

        if (status != OrderStatus.PENDING &&
            status != OrderStatus.RESERVED &&
            status != OrderStatus.PAYMENT_PENDING &&
            status != OrderStatus.PAYMENT_UNKNOWN) {

            throw new InvalidStateException(
                "Order cannot fail in current state"
            );
        }

        if (paymentId != null ||
            (status != OrderStatus.PENDING &&
             !safeCompensation)) {

            throw new InvalidStateException(
                "Compensation must be verified"
            );
        }

        raise(new OrderFailed(id, reason, now));
    }

    public void expire(Instant now) {

        requireStatus(OrderStatus.RESERVED);

        if (now.isBefore(reservationExpiresAt)) {
            throw new InvalidStateException(
                "Order has not expired"
            );
        }

        raise(new OrderExpired(id, now));
    }

    public void requestCancellation(Instant now) {

        requireStatus(OrderStatus.CONFIRMED);

        raise(new CancellationRequested(id, now));
    }

    public void cancel(
        boolean cancellationConfirmed,
        Instant now
    ) {

        requireStatus(OrderStatus.CANCELLATION_PENDING);

        if (!cancellationConfirmed) {
            throw new InvalidStateException(
                "Cancellation must be confirmed"
            );
        }

        raise(new OrderCancelled(id, now));
    }

    public void requestRefund(Instant now) {

        requireStatus(OrderStatus.CANCELLED);

        raise(new RefundRequested(id, now));
    }

    public void refund(Instant now) {

        requireStatus(OrderStatus.REFUND_PENDING);

        raise(new OrderRefunded(id, now));
    }

    private void raise(DomainEvent event) {

        apply(event);

        pendingEvents.add(event);
    }

    private void apply(DomainEvent event) {

        if (event instanceof OrderCreated e) {

            if (id != null) {
                throw new DomainException(
                    "Order already initialized"
                );
            }

            id = e.aggregateId();
            attendeeId = e.attendeeId();
            eventId = e.eventId();
            items = List.copyOf(e.items());
            createdAt = e.occurredAt();
            status = OrderStatus.PENDING;

        } else {

            if (!Objects.equals(id, event.aggregateId())) {
                throw new DomainException(
                    "Invalid aggregate identifier"
                );
            }

            if (event instanceof SeatsReserved e) {

                items = List.copyOf(e.items());

                totalAmount = items.stream()
                    .map(OrderItem::totalAmount)
                    .reduce(
                        BigDecimal.ZERO,
                        BigDecimal::add
                    );

                reservationExpiresAt = e.expiresAt();
                status = OrderStatus.RESERVED;

            } else if (event instanceof OrderPaymentStarted) {

                status = OrderStatus.PAYMENT_PENDING;

            } else if (event instanceof PaymentOutcomeUnknown) {

                status = OrderStatus.PAYMENT_UNKNOWN;

            } else if (event instanceof PaymentSucceeded e) {

                paymentId = e.paymentId();

            } else if (event instanceof OrderConfirmed) {

                status = OrderStatus.CONFIRMED;

            } else if (event instanceof OrderFailed) {

                status = OrderStatus.FAILED;

            } else if (event instanceof OrderExpired) {

                status = OrderStatus.EXPIRED;

            } else if (event instanceof CancellationRequested) {

                status = OrderStatus.CANCELLATION_PENDING;

            } else if (event instanceof OrderCancelled) {

                status = OrderStatus.CANCELLED;

            } else if (event instanceof RefundRequested) {

                status = OrderStatus.REFUND_PENDING;

            } else if (event instanceof OrderRefunded) {

                status = OrderStatus.REFUNDED;

            } else {
                throw new DomainException(
                    "Unsupported event type"
                );
            }
        }

        version++;
    }

    public static Order replay(
        List<DomainEvent> history
    ) {

        if (history == null || history.isEmpty()) {
            throw new DomainException(
                "Order history is empty"
            );
        }

        Order order = new Order();

        for (DomainEvent event : history) {
            order.apply(event);
        }

        return order;
    }

    private void requireStatus(OrderStatus expected) {

        if (status != expected) {
            throw new InvalidStateException(
                "Expected " + expected + " but was " + status
            );
        }
    }

    private void requirePaymentState() {

        if (status != OrderStatus.PAYMENT_PENDING &&
            status != OrderStatus.PAYMENT_UNKNOWN) {

            throw new InvalidStateException(
                "Order is not awaiting payment"
            );
        }
    }

    public List<DomainEvent> pendingEvents() {
        return List.copyOf(pendingEvents);
    }

    public void markEventsCommitted() {
        pendingEvents.clear();
    }

    public UUID getId() { return id; }
    public UUID getAttendeeId() { return attendeeId; }
    public UUID getEventId() { return eventId; }
    public List<OrderItem> getItems() { return items; }
    public BigDecimal getTotalAmount() { return totalAmount; }
    public String getCurrency() { return currency; }
    public OrderStatus getStatus() { return status; }
    public UUID getPaymentId() { return paymentId; }
    public Instant getReservationExpiresAt() {
        return reservationExpiresAt;
    }
    public Instant getCreatedAt() { return createdAt; }
    public long getVersion() { return version; }
}
'@

# 10. TicketEvents

New-JavaFile "event/TicketEvents.java" @'
package com.eventhub.booking.domain.event;

import java.time.Instant;
import java.util.UUID;

public final class TicketEvents {

    private TicketEvents() {}

    public record TicketIssued(
        UUID aggregateId,
        UUID orderId,
        UUID eventId,
        UUID ticketTypeId,
        UUID attendeeId,
        String issuanceKey,
        String code,
        Instant occurredAt
    ) implements DomainEvent {}

    public record TicketCheckedIn(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record TicketCancelled(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}

    public record TicketDocumentGenerated(
        UUID aggregateId,
        String documentPath,
        Instant occurredAt
    ) implements DomainEvent {}

    public record TicketDocumentFailed(
        UUID aggregateId,
        Instant occurredAt
    ) implements DomainEvent {}
}
'@

# 11. Ticket Aggregate

New-JavaFile "model/Ticket.java" @'
package com.eventhub.booking.domain.model;

import com.eventhub.booking.domain.event.DomainEvent;
import com.eventhub.booking.domain.event.TicketEvents.*;
import com.eventhub.booking.domain.exception.*;

import java.time.Instant;
import java.util.*;

public class Ticket {

    private UUID id;
    private UUID orderId;
    private UUID eventId;
    private UUID ticketTypeId;
    private UUID attendeeId;

    private String issuanceKey;
    private String code;

    private TicketStatus status;
    private DocumentStatus documentStatus;

    private String documentPath;

    private Instant issuedAt;
    private Instant checkedInAt;

    private long version;

    private final List<DomainEvent> pendingEvents =
        new ArrayList<>();

    private Ticket() {}

    public static Ticket issue(
        UUID orderId,
        UUID eventId,
        UUID ticketTypeId,
        UUID attendeeId,
        String issuanceKey,
        Instant now
    ) {

        Objects.requireNonNull(orderId);
        Objects.requireNonNull(eventId);
        Objects.requireNonNull(ticketTypeId);
        Objects.requireNonNull(attendeeId);

        if (issuanceKey == null || issuanceKey.isBlank()) {
            throw new DomainException(
                "Issuance key is required"
            );
        }

        Ticket ticket = new Ticket();

        ticket.raise(new TicketIssued(
            UUID.randomUUID(),
            orderId,
            eventId,
            ticketTypeId,
            attendeeId,
            issuanceKey,
            UUID.randomUUID().toString(),
            now
        ));

        return ticket;
    }

    public void checkIn(Instant now) {

        if (status != TicketStatus.ISSUED) {
            throw new InvalidStateException(
                "Ticket cannot be checked in"
            );
        }

        raise(new TicketCheckedIn(id, now));
    }

    public void cancel(Instant now) {

        if (status == TicketStatus.CANCELLED) {
            return;
        }

        if (status == TicketStatus.CHECKED_IN) {
            throw new InvalidStateException(
                "Used ticket cannot be cancelled"
            );
        }

        raise(new TicketCancelled(id, now));
    }

    public void documentGenerated(
        String path,
        Instant now
    ) {

        if (status == TicketStatus.CANCELLED) {
            throw new InvalidStateException(
                "Ticket is cancelled"
            );
        }

        if (path == null || path.isBlank()) {
            throw new DomainException(
                "Document path is required"
            );
        }

        if (documentStatus == DocumentStatus.GENERATED) {

            if (Objects.equals(documentPath, path)) {
                return;
            }

            throw new InvalidStateException(
                "Document already generated"
            );
        }

        raise(new TicketDocumentGenerated(
            id, path, now
        ));
    }

    public void documentFailed(Instant now) {

        if (documentStatus == DocumentStatus.GENERATED ||
            documentStatus == DocumentStatus.FAILED ||
            status == TicketStatus.CANCELLED) {
            return;
        }

        raise(new TicketDocumentFailed(id, now));
    }

    private void raise(DomainEvent event) {

        apply(event);
        pendingEvents.add(event);
    }

    private void apply(DomainEvent event) {

        if (event instanceof TicketIssued e) {

            if (id != null) {
                throw new DomainException(
                    "Ticket already initialized"
                );
            }

            id = e.aggregateId();
            orderId = e.orderId();
            eventId = e.eventId();
            ticketTypeId = e.ticketTypeId();
            attendeeId = e.attendeeId();
            issuanceKey = e.issuanceKey();
            code = e.code();
            issuedAt = e.occurredAt();

            status = TicketStatus.ISSUED;
            documentStatus = DocumentStatus.PENDING;

        } else {

            if (!Objects.equals(id, event.aggregateId())) {
                throw new DomainException(
                    "Invalid ticket identifier"
                );
            }

            if (event instanceof TicketCheckedIn e) {

                status = TicketStatus.CHECKED_IN;
                checkedInAt = e.occurredAt();

            } else if (event instanceof TicketCancelled) {

                status = TicketStatus.CANCELLED;

            } else if (event instanceof TicketDocumentGenerated e) {

                documentStatus = DocumentStatus.GENERATED;
                documentPath = e.documentPath();

            } else if (event instanceof TicketDocumentFailed) {

                documentStatus = DocumentStatus.FAILED;

            } else {
                throw new DomainException(
                    "Unsupported ticket event"
                );
            }
        }

        version++;
    }

    public static Ticket replay(
        List<DomainEvent> history
    ) {

        if (history == null || history.isEmpty()) {
            throw new DomainException(
                "Ticket history is empty"
            );
        }

        Ticket ticket = new Ticket();

        for (DomainEvent event : history) {
            ticket.apply(event);
        }

        return ticket;
    }

    public List<DomainEvent> pendingEvents() {
        return List.copyOf(pendingEvents);
    }

    public void markEventsCommitted() {
        pendingEvents.clear();
    }

    public UUID getId() { return id; }
    public UUID getOrderId() { return orderId; }
    public UUID getEventId() { return eventId; }
    public UUID getTicketTypeId() { return ticketTypeId; }
    public UUID getAttendeeId() { return attendeeId; }
    public String getIssuanceKey() { return issuanceKey; }
    public String getCode() { return code; }
    public TicketStatus getStatus() { return status; }
    public DocumentStatus getDocumentStatus() {
        return documentStatus;
    }
    public String getDocumentPath() { return documentPath; }
    public Instant getIssuedAt() { return issuedAt; }
    public Instant getCheckedInAt() { return checkedInAt; }
    public long getVersion() { return version; }
}
'@

Write-Host ""
Write-Host "========================================"
Write-Host "Booking domain generated successfully" `
    -ForegroundColor Green
Write-Host "========================================"
