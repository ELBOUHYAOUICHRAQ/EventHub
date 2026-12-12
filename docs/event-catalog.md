
# EventHub — Event and Command Catalog

**Author:** Ichraq Elbouhyaoui
**Project:** Cloud Application Development
**Version:** 1.0
**Status:** Initial design

---

## 1. Introduction

This document defines the commands, domain events,
message contracts and asynchronous communication
mechanisms used by EventHub.

RabbitMQ is used as the message broker.

The messaging architecture supports:

- Event-driven communication.
- Saga orchestration.
- Event Sourcing.
- CQRS projections.
- Transactional Outbox.
- Idempotent message processing.
- Asynchronous ticket generation.
- Notifications.
- Distributed tracing.

## 2. Commands and Domain Events

### 2.1. Command

A command represents a request to perform
a business operation.

A command is directed to a responsible service
and may be accepted or rejected.

Examples:

- ReserveSeats
- ProcessPayment
- ReleaseSeats
- ProcessRefund

### 2.2. Domain Event

A domain event represents a business fact
that has already occurred.

Events are immutable and may be consumed
by multiple interested services.

Examples:

- SeatsReserved
- PaymentSucceeded
- OrderConfirmed
- TicketIssued

## 3. RabbitMQ Architecture

### 3.1. Exchanges

| Exchange | Type | Purpose |
|----------|------|---------|
| eventhub.commands | Topic | Distributed business commands |
| eventhub.events | Topic | Domain and integration events |
| eventhub.dlx | Topic | Dead letter routing |

Commands and events use separate exchanges
to clarify their responsibilities.

### 3.2. Queues

| Queue | Consumer |
|-------|----------|
| event.queue | Event Service |
| booking.queue | Booking Service |
| payment.queue | Payment Service |
| query.queue | Query Service |
| ticket-generator.queue | FaaS Trigger |
| notification.queue | Notification Adapter |

Queues and exchanges will be durable.

Persistent messages and publisher confirms
will be used for reliable publication.

### 3.3. Dead Letter Queues

| Main Queue | Dead Letter Queue |
|------------|-------------------|
| event.queue | event.dlq |
| booking.queue | booking.dlq |
| payment.queue | payment.dlq |
| query.queue | query.dlq |
| ticket-generator.queue | ticket-generator.dlq |
| notification.queue | notification.dlq |

Messages that cannot be processed after
the configured retry policy are routed
to their corresponding dead letter queue.

Dead letter messages must be inspectable
and recoverable through controlled operations.

## 4. Common Message Envelope

| Field | Type | Description |
|-------|------|-------------|
| messageId | UUID | Unique message identifier |
| messageType | String | Command or event name |
| messageKind | String | COMMAND or EVENT |
| schemaVersion | Integer | Message contract version |
| aggregateId | UUID | Related aggregate identifier |
| aggregateType | String | Aggregate category |
| aggregateVersion | Long | Aggregate event sequence, when applicable |
| correlationId | UUID | Business workflow identifier |
| causationId | UUID | Identifier of the triggering message |
| producer | String | Producing service |
| occurredAt | Instant | Message creation timestamp |
| payload | JSON | Business information |

All messages use JSON serialization.

Timestamps are represented in UTC.

Monetary values use decimal precision.

Message identifiers remain stable during retries.

For published domain events, messageId
corresponds to the event identifier.

Commands may omit aggregateVersion when
no aggregate modification has occurred.

## 5. Command Catalog

| Command | Producer | Consumer | Routing Key |
|---------|----------|----------|-------------|
| ReserveSeats | Booking | Event | event.reserve-seats |
| StartReservationPayment | Booking | Event | event.start-payment |
| ConfirmReservation | Booking | Event | event.confirm-reservation |
| ReleaseSeats | Booking | Event | event.release-seats |
| RestoreSoldSeats | Booking | Event | event.restore-sold-seats |
| ProcessPayment | Booking | Payment | payment.process |
| ReconcilePayment | Booking | Payment | payment.reconcile |
| ProcessRefund | Booking | Payment | payment.refund |
| ReconcileRefund | Booking | Payment | payment.reconcile-refund |

All commands are published through
the eventhub.commands exchange.

## 6. Event Service Events

| Event | Consumers | Routing Key |
|-------|-----------|-------------|
| EventCreated | Query | event.created |
| EventUpdated | Query | event.updated |
| EventApproved | Query | event.approved |
| EventPublished | Query | event.published |
| EventSuspended | Query | event.suspended |
| EventCancelled | Booking, Query, Notification | event.cancelled |
| TicketTypeCreated | Query | ticket-type.created |
| TicketTypeUpdated | Query | ticket-type.updated |
| SeatsReserved | Booking, Query | reservation.held |
| ReservationRejected | Booking | reservation.rejected |
| ReservationPaymentStarted | Booking | reservation.payment-started |
| ReservationPaymentRejected | Booking | reservation.payment-rejected |
| ReservationConfirmed | Booking, Query | reservation.confirmed |
| ReservationConfirmationRejected | Booking | reservation.confirmation-rejected |
| ReservationExpired | Booking, Query | reservation.expired |
| SeatsReleased | Booking, Query | reservation.released |
| SoldSeatsRestored | Booking, Query | reservation.sold-restored |

Event Service is the authoritative owner
of event information and ticket inventory.

Inventory events contain sufficient information
to update and rebuild the capacity projection.

## 7. Booking Service Events

### 7.1. Order Events

| Event | Consumers | Routing Key |
|-------|-----------|-------------|
| OrderCreated | Query | order.created |
| OrderSeatsReserved | Internal Event Store | Internal |
| PaymentRequested | Internal Event Store | Internal |
| OrderPaymentSucceeded | Internal Event Store | Internal |
| OrderPaymentUnknown | Internal Event Store | Internal |
| OrderConfirmed | Query, Notification | order.confirmed |
| OrderFailed | Notification | order.failed |
| OrderExpired | Notification | order.expired |
| OrderCancellationRequested | Internal Event Store | Internal |
| OrderCancelled | Query, Notification | order.cancelled |
| OrderRefundRequested | Internal Event Store | Internal |
| OrderRefunded | Query, Notification | order.refunded |

Order events are stored in the Event Store.

Only events required by other services
are published as integration events.

PaymentRequested records the business
decision to initiate payment.

ProcessPayment is the distributed command
sent to Payment Service.

### 7.2. Ticket Events

| Event | Consumers | Routing Key |
|-------|-----------|-------------|
| TicketIssued | Query, FaaS Trigger | ticket.issued |
| TicketCheckedIn | Query | ticket.checked-in |
| TicketCancelled | Query | ticket.cancelled |
| TicketDocumentAttached | Internal Event Store | Internal |
| TicketDocumentGenerationFailed | Internal Event Store | Internal |

Ticket events are stored in independent
ticket aggregate event streams.

## 8. Payment Service Events

| Event | Consumers | Routing Key |
|-------|-----------|-------------|
| PaymentSucceeded | Booking, Query | payment.succeeded |
| PaymentFailed | Booking | payment.failed |
| PaymentUnknown | Booking | payment.unknown |
| RefundSucceeded | Booking, Query | refund.succeeded |
| RefundFailed | Booking | refund.failed |
| RefundUnknown | Booking | refund.unknown |

Payment Service owns payment and refund records.

A timeout is represented as an uncertain outcome
rather than a definitive failure.

## 9. FaaS Events

| Event | Producer | Consumer | Routing Key |
|-------|----------|----------|-------------|
| TicketDocumentGenerated | Ticket Generator | Booking | ticket.document.generated |
| TicketDocumentGenerationFailed | Ticket Generator or Trigger | Booking | ticket.document.failed |

The function generates ticket documents.

Booking Service records the document result
in the corresponding ticket event stream.

The FaaS function does not modify
the Booking Service database directly.

## 10. Message Payload Contracts

The following payloads define the initial
contracts for critical business operations.

Identifiers in examples are illustrative.

Production messages use UUID identifiers.

### 10.1. ReserveSeats

Producer: Booking Service.

Consumer: Event Service.

Routing key: event.reserve-seats.

```json
{
  "orderId": "order-001",
  "eventId": "event-001",
  "attendeeId": "user-001",
  "items": [
    {
      "ticketTypeId": "type-001",
      "quantity": 2
    }
  ],
  "reservationDurationSeconds": 600
}
```

Expected outcomes:

- SeatsReserved.
- ReservationRejected.

### 10.2. SeatsReserved

```json
{
  "orderId": "order-001",
  "eventId": "event-001",
  "expiresAt": "2026-12-12T10:10:00Z",
  "items": [
    {
      "reservationId": "reservation-001",
      "ticketTypeId": "type-001",
      "quantity": 2,
      "unitPrice": 200.00,
      "availableQuantity": 98,
      "reservedQuantity": 2,
      "soldQuantity": 0
    }
  ],
  "currency": "MAD"
}
```

The accepted prices are captured
in the Order aggregate.

### 10.3. ReservationRejected

```json
{
  "orderId": "order-001",
  "eventId": "event-001",
  "reason": "INSUFFICIENT_CAPACITY"
}
```

No payment may be initiated
for a rejected reservation.

### 10.4. StartReservationPayment

```json
{
  "orderId": "order-001",
  "reservationIds": [
    "reservation-001"
  ]
}
```

Event Service verifies that all reservations
are still active and have not expired.

It atomically transitions them to PAYMENT_PENDING.

Expected outcomes:

- ReservationPaymentStarted.
- ReservationPaymentRejected.

### 10.5. ProcessPayment

```json
{
  "orderId": "order-001",
  "attendeeId": "user-001",
  "eventId": "event-001",
  "amount": 400.00,
  "currency": "MAD",
  "idempotencyKey": "pay-order-001"
}
```

The amount is calculated by the backend.

The idempotency key is reused for retries.

### 10.6. PaymentSucceeded

```json
{
  "paymentId": "payment-001",
  "orderId": "order-001",
  "eventId": "event-001",
  "amount": 400.00,
  "currency": "MAD",
  "providerReference": "provider-001",
  "status": "SUCCEEDED"
}
```

Booking Service requests reservation confirmation.

Query Service updates financial projections.

### 10.7. PaymentFailed

```json
{
  "paymentId": "payment-001",
  "orderId": "order-001",
  "reason": "PAYMENT_DECLINED",
  "status": "FAILED"
}
```

Booking Service starts compensation
by requesting the release of reserved seats.

### 10.8. PaymentUnknown

```json
{
  "paymentId": "payment-001",
  "orderId": "order-001",
  "reason": "PROVIDER_TIMEOUT",
  "status": "UNKNOWN"
}
```

Booking Service waits for reconciliation.

A new independent payment must not be initiated.

### 10.9. ReconcilePayment

```json
{
  "paymentId": "payment-001",
  "orderId": "order-001",
  "idempotencyKey": "pay-order-001"
}
```

Payment Service checks the provider's
authoritative payment status.

### 10.10. ConfirmReservation

```json
{
  "orderId": "order-001",
  "reservationIds": [
    "reservation-001"
  ],
  "paymentId": "payment-001"
}
```

Event Service atomically confirms
the eligible reservations.

### 10.11. ReservationConfirmed

```json
{
  "orderId": "order-001",
  "eventId": "event-001",
  "items": [
    {
      "reservationId": "reservation-001",
      "ticketTypeId": "type-001",
      "quantity": 2,
      "availableQuantity": 98,
      "reservedQuantity": 0,
      "soldQuantity": 2
    }
  ]
}
```

Booking Service can now confirm the order
and initiate ticket issuance.

### 10.12. ReleaseSeats

```json
{
  "orderId": "order-001",
  "reservationIds": [
    "reservation-001"
  ],
  "reason": "PAYMENT_FAILED"
}
```

This command must be idempotent.

### 10.13. SeatsReleased

```json
{
  "orderId": "order-001",
  "eventId": "event-001",
  "items": [
    {
      "reservationId": "reservation-001",
      "ticketTypeId": "type-001",
      "quantity": 2,
      "availableQuantity": 100,
      "reservedQuantity": 0,
      "soldQuantity": 0
    }
  ],
  "reason": "PAYMENT_FAILED"
}
```

### 10.14. OrderConfirmed

```json
{
  "orderId": "order-001",
  "attendeeId": "user-001",
  "eventId": "event-001",
  "paymentId": "payment-001",
  "totalAmount": 400.00,
  "currency": "MAD",
  "ticketQuantity": 2,
  "status": "CONFIRMED"
}
```

The event indicates that payment and
reservation confirmation have succeeded.

### 10.15. TicketIssued

```json
{
  "ticketId": "ticket-001",
  "orderId": "order-001",
  "eventId": "event-001",
  "ticketTypeId": "type-001",
  "attendeeId": "user-001",
  "eventName": "Cloud Tech Conference",
  "venue": "INPT",
  "startDate": "2027-01-15T09:00:00Z",
  "verificationCode": "secure-random-code",
  "status": "ISSUED"
}
```

The FaaS function generates the PDF and QR code.

Sensitive verification codes must not
be exposed in application logs.

### 10.16. TicketDocumentGenerated

```json
{
  "ticketId": "ticket-001",
  "orderId": "order-001",
  "documentPath": "tickets/ticket-001.pdf",
  "documentStatus": "GENERATED"
}
```

Booking Service attaches the document
reference to the ticket aggregate.

### 10.17. TicketCheckedIn

```json
{
  "ticketId": "ticket-001",
  "eventId": "event-001",
  "organizerId": "organizer-001",
  "checkedInAt": "2027-01-15T09:15:00Z"
}
```

Query Service updates check-in statistics.

### 10.18. ProcessRefund

```json
{
  "refundId": "refund-001",
  "paymentId": "payment-001",
  "orderId": "order-001",
  "eventId": "event-001",
  "amount": 200.00,
  "currency": "MAD",
  "reason": "ATTENDEE_CANCELLATION",
  "idempotencyKey": "refund-order-001"
}
```

The refund amount is calculated
according to the applicable refund policy.

### 10.19. RefundSucceeded

```json
{
  "refundId": "refund-001",
  "paymentId": "payment-001",
  "orderId": "order-001",
  "eventId": "event-001",
  "amount": 200.00,
  "currency": "MAD",
  "status": "SUCCEEDED"
}
```

Booking Service completes the refund workflow.

Query Service updates refunded amounts.

### 10.20. EventCancelled

```json
{
  "eventId": "event-001",
  "organizerId": "organizer-001",
  "reason": "ORGANIZER_CANCELLATION",
  "cancelledAt": "2026-12-12T12:00:00Z"
}
```

Booking Service coordinates affected orders,
ticket invalidation and required refunds.

### 10.21. Additional Payload Requirements

EventCreated and EventUpdated:

- eventId
- organizerId
- title
- status
- startDate

TicketTypeCreated and TicketTypeUpdated:

- eventId
- ticketTypeId
- price
- capacity
- availableQuantity
- reservedQuantity
- soldQuantity

ReservationExpired:

- orderId
- eventId
- affected reservation identifiers
- released quantities
- resulting inventory values

ReservationPaymentStarted:

- orderId
- reservationIds

ReservationPaymentRejected and
ReservationConfirmationRejected:

- orderId
- reservationIds
- reason

RestoreSoldSeats and SoldSeatsRestored:

- orderId
- eventId
- cancellationId
- affected ticket types and quantities
- resulting inventory values in the event

TicketCancelled:

- ticketId
- orderId
- eventId
- reason

RefundFailed and RefundUnknown:

- refundId
- paymentId
- orderId
- reason
- status

ReconcileRefund:

- refundId
- paymentId
- idempotencyKey

The remaining event schemas will be finalized
during implementation of their corresponding
business use cases.

## 11. Queue Bindings

### 11.1. Command Bindings

| Queue | Exchange | Binding Key |
|-------|----------|-------------|
| event.queue | eventhub.commands | event.* |
| payment.queue | eventhub.commands | payment.* |

### 11.2. Event Bindings

| Queue | Binding Keys |
|-------|--------------|
| booking.queue | reservation.*, payment.*, refund.*, ticket.document.*, event.cancelled |
| query.queue | event.*, ticket-type.*, reservation.held, reservation.confirmed, reservation.expired, reservation.released, reservation.sold-restored, payment.succeeded, refund.succeeded, order.created, order.confirmed, order.cancelled, order.refunded, ticket.issued, ticket.checked-in, ticket.cancelled |
| ticket-generator.queue | ticket.issued |
| notification.queue | order.confirmed, order.failed, order.expired, order.cancelled, order.refunded, event.cancelled |

All event bindings use the eventhub.events exchange.

Binding patterns will be refined to avoid
unnecessary message consumption.

## 12. Saga Workflows

### 12.1. Successful Booking

1. Booking records OrderCreated.
2. Booking publishes ReserveSeats.
3. Event publishes SeatsReserved.
4. Booking records the accepted reservation.
5. The attendee requests payment.
6. Booking publishes StartReservationPayment.
7. Event publishes ReservationPaymentStarted.
8. Booking records PaymentRequested.
9. Booking publishes ProcessPayment.
10. Payment publishes PaymentSucceeded.
11. Booking publishes ConfirmReservation.
12. Event publishes ReservationConfirmed.
13. Booking records and publishes OrderConfirmed.
14. Booking records and publishes TicketIssued.
15. FaaS generates the ticket document.
16. FaaS publishes TicketDocumentGenerated.
17. Booking attaches the document reference.
18. Query updates the relevant projections.

### 12.2. Payment Failure

1. Payment publishes PaymentFailed.
2. Booking publishes ReleaseSeats.
3. Event restores the reserved capacity.
4. Event publishes SeatsReleased.
5. Booking records and publishes OrderFailed.
6. Notification Adapter processes the failure notification.

### 12.3. Payment Timeout

1. Payment publishes PaymentUnknown.
2. Booking persists the uncertain workflow state.
3. Booking publishes ReconcilePayment.
4. Payment checks the provider status.
5. The final payment outcome is published.
6. Booking resumes confirmation or compensation.

If payment succeeds but the reservation
cannot be confirmed, Booking initiates
a compensating refund.

### 12.4. Reservation Expiration

1. Event Service detects an expired HELD reservation.
2. Event Service releases its capacity atomically.
3. Event publishes ReservationExpired.
4. Booking records OrderExpired.

Reservations in PAYMENT_PENDING are handled
through reconciliation and recovery policies.

### 12.5. Cancellation and Refund

1. Booking validates cancellation eligibility.
2. Booking records the cancellation request.
3. Booking calculates the refund amount.
4. Booking invalidates the affected tickets.
5. Booking publishes ProcessRefund if required.
6. Payment publishes the refund outcome.
7. Booking completes the cancellation workflow.
8. Booking requests capacity restoration when eligible.
9. Query updates sales and financial projections.
10. Notification Adapter sends the cancellation notification.

All cancellation and refund steps must
support retries and idempotent processing.

## 13. Event Sourcing

Order and Ticket aggregates are event-sourced.

Their complete business event history is
stored in the Booking Service Event Store.

The Event Store is the authoritative
source of truth.

Events are appended using expected
aggregate versions.

Aggregate state is reconstructed by
applying historical events in order.

Event replay must not trigger:

- External payments.
- External refunds.
- Notifications.
- New ticket document generation.

Not every stored domain event needs
to be published to RabbitMQ.

Integration events are published when
other components require the information.

## 14. CQRS Event Consumption

Query Service consumes integration events
and updates its read models.

| Event | Projection Effect |
|-------|-------------------|
| EventCreated | Initialize event information |
| EventUpdated | Update event information |
| TicketTypeCreated | Initialize ticket inventory |
| TicketTypeUpdated | Update capacity information |
| SeatsReserved | Update reserved and available quantities |
| SeatsReleased | Update released capacity |
| ReservationExpired | Update released capacity |
| ReservationConfirmed | Update confirmed inventory |
| SoldSeatsRestored | Update restored inventory |
| PaymentSucceeded | Increase captured revenue |
| RefundSucceeded | Increase refunded amount |
| TicketIssued | Update issued ticket statistics |
| TicketCheckedIn | Increase check-in count |
| TicketCancelled | Update valid ticket statistics |

Revenue is updated from PaymentSucceeded.

Refunded amounts are updated from RefundSucceeded.

OrderConfirmed and OrderRefunded must not
count the same financial operation again.

Inventory quantities are derived from
authoritative Event Service inventory events.

Relevant events are stored in a durable
projection event log.

Projection rebuilding must preserve required
ordering and handle delayed or duplicate events.

## 15. Transactional Outbox

Event Service, Booking Service and Payment Service
use the Transactional Outbox pattern.

Business changes and outgoing messages
are committed in the same local transaction.

An outbox publisher sends pending messages
to the appropriate RabbitMQ exchange.

Messages are marked as published only
after successful broker confirmation.

Unroutable messages must also be detected.

A publisher crash may cause duplicate publication.

Consumers must therefore be idempotent.

## 16. Message Idempotency

Each message has a unique messageId.

Consumers use processed_messages or
equivalent business uniqueness constraints.

Message processing and local business changes
must be committed atomically.

Acknowledgement occurs after successful commit.

External payments and refunds additionally
require provider-level idempotency keys.

Ticket document generation uses a stable
document path and recoverable processing.

Repeated delivery must not create
duplicate business effects.

## 17. Message Ordering

RabbitMQ does not guarantee a single global
business event order across all services.

Multiple consumers, retries and redelivery
may affect processing order.

Event-sourced aggregates use aggregateVersion
to preserve their own event ordering.

State-based inventory records will also
use versions where required for projections.

Consumers must detect stale updates
and handle missing or delayed events.

## 18. Event Versioning

Two independent versions are maintained.

### Aggregate Version

Represents the position of an event
within an aggregate's event stream.

It supports ordering and optimistic concurrency.

### Schema Version

Represents the structure of a message payload.

It supports backward-compatible contract evolution.

Existing stored events must not be modified.

Older event formats are supported through
compatible readers or upcasting.

## 19. Error Handling

Temporary failures are handled using
bounded retries with exponential backoff.

Permanent or repeatedly failing messages
are routed to Dead Letter Queues.

Business rejections are published as
explicit business outcomes.

A business rejection is not automatically
a technical messaging failure.

Consumers must avoid infinite retry loops.

## 20. Distributed Tracing

EventHub uses OpenTelemetry and Jaeger.

Trace context is propagated through:

- HTTP request headers.
- RabbitMQ message headers.
- Transactional Outbox headers.
- FaaS invocation context.

The following W3C Trace Context headers
are propagated where applicable:

- traceparent
- tracestate

The correlationId identifies the business workflow.

The causationId identifies the triggering message.

The traceId identifies the technical trace.

These identifiers have different responsibilities.

OpenTelemetry Collector receives and
exports distributed traces to Jaeger.

The booking workflow must be traceable
across the Gateway, business services,
RabbitMQ and the FaaS function.

Long-running workflows may use related
traces and span links.

## 21. Notification Processing

Notification Adapter consumes relevant
business events.

Supported notifications include:

- Purchase confirmation.
- Payment failure.
- Reservation expiration.
- Order cancellation.
- Event cancellation.
- Event reminders.

Reminders are generated through scheduled
processing of eligible upcoming events.

Notifications may be simulated.

Notification failures must not invalidate
successful business operations.

Notification delivery must be idempotent.

## 22. Security

Messages must not contain:

- Passwords.
- Authentication tokens.
- Payment card information.
- Unnecessary personal information.

RabbitMQ access is restricted to
authorized application components.

Broker credentials are configured
through environment variables.

Message payloads must be validated
before business processing.

Sensitive ticket verification information
must be protected from unauthorized access.

## 23. Testing Strategy

Messaging contracts will be validated through:

- JSON serialization tests.
- Producer and consumer contract tests.
- RabbitMQ integration tests.
- Duplicate message tests.
- Message ordering tests.
- Outbox recovery tests.
- Dead letter queue tests.
- Saga compensation tests.
- Event replay tests.
- Distributed tracing tests.

## 24. Conclusion

The EventHub messaging architecture supports
reliable asynchronous communication between
independent business services.

Commands coordinate distributed operations.

Domain events describe business facts.

Transactional Outbox, idempotent consumers,
event versioning and durable event storage
support distributed consistency and recovery.

This catalog will evolve during implementation
while preserving compatible message contracts.
