
# EventHub — Data Model

**Author:** Ichraq Elbouhyaoui
**Project:** Cloud Application Development
**Version:** 1.1
**Status:** Initial design

---

## 1. Introduction

This document defines the domain models, database ownership,
persistence strategies, entity relationships and consistency
constraints of EventHub.

The application follows the Database per Service pattern.

Each business microservice owns its data and exposes
information through REST APIs or asynchronous messages.

The data model supports:

- Event management.
- Concurrent ticket reservations.
- Order and ticket Event Sourcing.
- Distributed Saga orchestration.
- Payment and refund processing.
- CQRS read models.
- Transactional Outbox.
- Idempotent message processing.
- Event replay.
- Distributed tracing with OpenTelemetry and Jaeger.

## 2. Database Ownership

| Service | Database | Persistence Strategy |
|---------|----------|----------------------|
| Event Service | event_db | State-based persistence |
| Booking Service | booking_db | Event Sourcing |
| Payment Service | payment_db | State-based persistence |
| Query Service | query_db | CQRS read models |
| Identity and Profiles | Supabase | BaaS |

A single PostgreSQL instance will host four isolated
logical databases for local development.

Each service uses its own database credentials.

Cross-service references use identifiers rather than
cross-database foreign keys.

Services cannot directly access or modify
another service's database.

## 3. Common Data Types

| Java Type | PostgreSQL Type | Usage |
|-----------|-----------------|-------|
| UUID | UUID | Entity identifiers |
| String | VARCHAR | Names, codes and statuses |
| String | TEXT | Descriptions |
| int | INTEGER | Quantities |
| long | BIGINT | Event and entity versions |
| BigDecimal | NUMERIC(12,2) | Monetary values |
| Instant | TIMESTAMPTZ | Timestamps |
| boolean | BOOLEAN | Boolean attributes |
| Enum | VARCHAR | Business statuses |
| JSON object | JSONB | Event payloads and message headers |

Monetary values use decimal arithmetic.

The initial supported currency is MAD.

Timestamps are represented using UTC instants.

UUID identifiers allow independent identifier
generation across distributed services.

## 4. Event Service Data Model

Database: event_db.

Event Service is the authoritative owner
of event information and ticket inventory.

### 4.1. Event

| Attribute | Java Type | Constraint |
|-----------|-----------|------------|
| id | UUID | Primary key |
| organizerId | UUID | Required external reference |
| title | String | Required |
| description | String | Required |
| city | String | Required |
| venue | String | Required |
| category | String | Required |
| startDate | Instant | Required |
| endDate | Instant | After startDate |
| status | EventStatus | Required |
| version | long | Non-negative |
| createdAt | Instant | Required |
| updatedAt | Instant | Required |

EventStatus:

- DRAFT
- PENDING_APPROVAL
- APPROVED
- PUBLISHED
- SUSPENDED
- CANCELLED
- COMPLETED

Only published events can receive
new ticket reservations.

The version attribute supports concurrent
updates and ordered projection updates.

### 4.2. TicketType

| Attribute | Java Type | Constraint |
|-----------|-----------|------------|
| id | UUID | Primary key |
| eventId | UUID | Foreign key to events |
| name | String | Required |
| price | BigDecimal | Non-negative |
| capacity | int | Strictly positive |
| availableQuantity | int | Non-negative |
| reservedQuantity | int | Non-negative |
| soldQuantity | int | Non-negative |
| version | long | Non-negative |
| createdAt | Instant | Required |
| updatedAt | Instant | Required |

Inventory invariant:

capacity = availableQuantity
         + reservedQuantity
         + soldQuantity

All inventory quantities must remain non-negative.

Inventory changes must be atomic.

The version attribute increases when
the inventory state changes.

Inventory integration events include
the corresponding inventory version.

This allows Query Service to detect
stale inventory updates.

### 4.3. Reservation

| Attribute | Java Type | Constraint |
|-----------|-----------|------------|
| id | UUID | Primary key |
| orderId | UUID | Required external reference |
| ticketTypeId | UUID | Foreign key to ticket_types |
| quantity | int | Strictly positive |
| unitPrice | BigDecimal | Non-negative |
| currency | String | Required |
| status | ReservationStatus | Required |
| expiresAt | Instant | Required |
| paymentStartedAt | Instant | Optional |
| version | long | Non-negative |
| createdAt | Instant | Required |
| updatedAt | Instant | Required |

ReservationStatus:

- HELD
- PAYMENT_PENDING
- CONFIRMED
- RELEASED
- EXPIRED

A reservation is initially valid for 10 minutes.

The accepted unit price is captured
when the reservation is created.

The combination of orderId and ticketTypeId
must be unique within the initial booking workflow.

Repeated reservation commands must not
reserve additional capacity.

An order containing multiple ticket types
must reserve all requested items atomically
or compensate partially completed reservations.

### 4.4. Reservation Lifecycle

Allowed main transitions:

| Current State | Next State | Condition |
|---------------|------------|-----------|
| HELD | PAYMENT_PENDING | Payment requested before expiration |
| HELD | EXPIRED | Reservation duration exceeded |
| HELD | RELEASED | Reservation cancelled |
| PAYMENT_PENDING | CONFIRMED | Payment successfully confirmed |
| PAYMENT_PENDING | RELEASED | Definitive failure or safe compensation |

The StartReservationPayment command atomically
checks reservation eligibility and changes
its state to PAYMENT_PENDING.

The paymentStartedAt timestamp records
the beginning of payment processing.

Reservations in PAYMENT_PENDING must not
be automatically released solely because
the original reservation deadline has passed.

Uncertain payments require reconciliation.

Reservation confirmation, expiration and release
must be protected against conflicting updates.

Confirmed inventory restoration after cancellation
is handled as a separate idempotent operation.

### 4.5. Inventory Operations

| Operation | Available Quantity | Reserved Quantity | Sold Quantity |
|-----------|--------------------|-------------------|---------------|
| Reserve seats | Decrease | Increase | Unchanged |
| Confirm reservation | Unchanged | Decrease | Increase |
| Release reservation | Increase | Decrease | Unchanged |
| Expire reservation | Increase | Decrease | Unchanged |
| Restore eligible sold seats | Increase | Unchanged | Decrease |

All affected inventory quantities are
updated in the same local transaction.

The Event Service publishes authoritative
inventory values after successful changes.

### 4.6. Inventory Restoration

Confirmed ticket cancellation may require
restoration of previously sold capacity.

A durable inventory_restorations table
records restoration operations.

| Attribute | Java Type | Constraint |
|-----------|-----------|------------|
| id | UUID | Primary key |
| cancellationId | UUID | Required |
| orderId | UUID | Required external reference |
| ticketTypeId | UUID | Foreign key to ticket_types |
| quantity | int | Strictly positive |
| createdAt | Instant | Required |

The combination of cancellationId and
ticketTypeId must be unique.

Restoration quantities must not exceed
the eligible confirmed quantities.

The restoration record and inventory update
must be committed atomically.

### 4.7. Relationships

- Event 1 to 0..* TicketType.
- TicketType 1 to 0..* Reservation.
- TicketType 1 to 0..* InventoryRestoration.
- UserProfile 1 to 0..* Event (external reference).
- Order 1 to 0..* Reservation (external reference).

A published event must have at least
one ticket type.

### 4.8. Tables

- events
- ticket_types
- reservations
- inventory_restorations
- outbox_events
- processed_messages

### 4.9. Persistence Justification

State-based persistence is selected because
Event Service requires efficient transactional
inventory management and event searches.

Full Event Sourcing is not necessary for this
service within the initial project scope.

Relevant business changes are still published
as integration events through the transactional outbox.

## 5. Booking Service Data Model

Database: booking_db.

Order and Ticket are separate event-sourced aggregates.

The Event Store is their authoritative source of truth.

### 5.1. Order Aggregate

| Attribute | Java Type |
|-----------|-----------|
| id | UUID |
| attendeeId | UUID |
| eventId | UUID |
| items | List of OrderItem |
| totalAmount | BigDecimal |
| currency | String |
| status | OrderStatus |
| paymentId | UUID |
| reservationExpiresAt | Instant |
| version | long |
| createdAt | Instant |

OrderStatus:

- PENDING
- RESERVED
- PAYMENT_PENDING
- PAYMENT_UNKNOWN
- CONFIRMED
- FAILED
- EXPIRED
- CANCELLATION_PENDING
- CANCELLED
- REFUND_PENDING
- REFUNDED

The Order aggregate validates business
state transitions before appending events.

An order cannot be confirmed without
successful payment and reservation confirmation.

### 5.2. OrderItem

| Attribute | Java Type |
|-----------|-----------|
| ticketTypeId | UUID |
| reservationId | UUID |
| quantity | int |
| unitPrice | BigDecimal |

OrderItem is part of the Order aggregate.

An order must contain at least one item.

All items must belong to the same event.

Reservation identifiers and accepted ticket prices
are captured when SeatsReserved is processed.

Total amount:

Sum of quantity multiplied by unitPrice
for all order items.

The backend calculates the total amount.

### 5.3. Ticket Aggregate

| Attribute | Java Type |
|-----------|-----------|
| id | UUID |
| orderId | UUID |
| eventId | UUID |
| ticketTypeId | UUID |
| attendeeId | UUID |
| issuanceKey | String |
| code | String |
| status | TicketStatus |
| documentStatus | DocumentStatus |
| documentPath | String |
| issuedAt | Instant |
| checkedInAt | Instant |
| version | long |

TicketStatus:

- ISSUED
- CHECKED_IN
- CANCELLED

DocumentStatus:

- PENDING
- GENERATED
- FAILED

Ticket codes must be unique and difficult to guess.

Ticket issuance must be idempotent.

A stable issuance identifier based on the order,
ticket type and ticket position prevents duplicates.

Ticket validity is independent of PDF generation status.

Ticket documents are generated by the FaaS function.

The TicketDocumentGenerated integration event
is processed by Booking Service.

Booking Service records TicketDocumentAttached
in the corresponding ticket event stream.

### 5.4. SagaInstance

| Attribute | Java Type |
|-----------|-----------|
| id | UUID |
| orderId | UUID |
| correlationId | UUID |
| sagaType | String |
| currentStep | String |
| status | SagaStatus |
| retryCount | int |
| lastError | String |
| nextRetryAt | Instant |
| version | long |
| createdAt | Instant |
| updatedAt | Instant |

SagaStatus:

- STARTED
- IN_PROGRESS
- WAITING_RECONCILIATION
- COMPENSATING
- COMPLETED
- FAILED
- COMPENSATED

Proposed Saga types:

- BOOKING
- CANCELLATION

Saga state is stored durably to support
workflow recovery after service interruption.

The correlationId identifies the business workflow.

The version attribute protects Saga state
against conflicting concurrent updates.

### 5.5. Saga Steps

Proposed booking Saga steps:

- ORDER_CREATED
- RESERVATION_REQUESTED
- SEATS_RESERVED
- RESERVATION_PAYMENT_START_REQUESTED
- RESERVATION_PAYMENT_STARTED
- PAYMENT_REQUESTED
- PAYMENT_UNKNOWN
- PAYMENT_SUCCEEDED
- RESERVATION_CONFIRMATION_REQUESTED
- RESERVATION_CONFIRMED
- ORDER_CONFIRMED
- TICKETS_ISSUED
- COMPENSATION_REQUESTED
- SEATS_RELEASED
- REFUND_REQUESTED
- COMPLETED

The Saga persists its current step
before or together with outgoing commands.

State transitions and outgoing messages
must be committed atomically where applicable.

### 5.6. Relationships

- Order 1 to 1..* OrderItem.
- Order 1 to 0..* Ticket.
- Order 1 to 0..* SagaInstance.
- UserProfile 1 to 0..* Order (external reference).
- Event 1 to 0..* Order (external reference).

Order and Ticket relationships are represented
in the event-sourced domain and read projections.

### 5.7. Tables

- event_store
- saga_instances
- order_projection
- ticket_projection
- outbox_events
- processed_messages

## 6. Event Store

### 6.1. Event Structure

| Attribute | PostgreSQL Type | Constraint |
|-----------|-----------------|------------|
| event_id | UUID | Primary key |
| aggregate_id | UUID | Required |
| aggregate_type | VARCHAR(100) | Required |
| event_type | VARCHAR(100) | Required |
| aggregate_version | BIGINT | Strictly positive |
| schema_version | INTEGER | Strictly positive |
| payload | JSONB | Required |
| correlation_id | UUID | Workflow reference |
| causation_id | UUID | Optional triggering message reference |
| created_at | TIMESTAMPTZ | Required |

### 6.2. SQL Definition

```sql
CREATE TABLE event_store (
    event_id UUID PRIMARY KEY,
    aggregate_id UUID NOT NULL,
    aggregate_type VARCHAR(100) NOT NULL,
    event_type VARCHAR(100) NOT NULL,
    aggregate_version BIGINT NOT NULL
        CHECK (aggregate_version > 0),
    schema_version INTEGER NOT NULL
        CHECK (schema_version > 0),
    payload JSONB NOT NULL,
    correlation_id UUID,
    causation_id UUID,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (
        aggregate_type,
        aggregate_id,
        aggregate_version
    )
);
```

### 6.3. Event Sourcing Rules

- Events are immutable and append-only.
- Aggregate state is reconstructed by replay.
- Events are replayed in aggregate version order.
- Concurrent appends use expected aggregate versions.
- Conflicting writes are rejected.
- Schema versions support event evolution.
- Historical event formats remain readable.
- Replay must not execute external side effects.
- Stored domain events are not necessarily published.
- Integration events are published when required
  by other services.

### 6.4. Order Events

Proposed Order aggregate events:

- OrderCreated
- OrderSeatsReserved
- PaymentRequested
- OrderPaymentSucceeded
- OrderPaymentUnknown
- OrderConfirmed
- OrderFailed
- OrderExpired
- OrderCancellationRequested
- OrderCancelled
- OrderRefundRequested
- OrderRefunded

PaymentRequested is an internal domain event
recording the decision to initiate payment.

ProcessPayment is the distributed command
published to Payment Service.

### 6.5. Ticket Events

Proposed Ticket aggregate events:

- TicketIssued
- TicketDocumentAttached
- TicketDocumentGenerationFailed
- TicketCheckedIn
- TicketCancelled

The complete event and command catalog is
defined in docs/event-catalog.md.

### 6.6. Order Read Projection

The order_projection table provides efficient
access to current order information.

| Column | PostgreSQL Type |
|--------|-----------------|
| order_id | UUID |
| attendee_id | UUID |
| event_id | UUID |
| payment_id | UUID |
| total_amount | NUMERIC(12,2) |
| currency | VARCHAR(3) |
| status | VARCHAR(50) |
| aggregate_version | BIGINT |
| reservation_expires_at | TIMESTAMPTZ |
| created_at | TIMESTAMPTZ |
| updated_at | TIMESTAMPTZ |

The order_id is the primary key.

### 6.7. Ticket Read Projection

The ticket_projection table provides efficient
ticket lookup and document access.

| Column | PostgreSQL Type |
|--------|-----------------|
| ticket_id | UUID |
| order_id | UUID |
| event_id | UUID |
| attendee_id | UUID |
| ticket_type_id | UUID |
| issuance_key | VARCHAR(200) |
| code | VARCHAR(255) |
| status | VARCHAR(50) |
| document_status | VARCHAR(50) |
| document_path | TEXT |
| aggregate_version | BIGINT |
| issued_at | TIMESTAMPTZ |
| checked_in_at | TIMESTAMPTZ |
| updated_at | TIMESTAMPTZ |

The ticket_id is the primary key.

Ticket codes and issuance keys must be unique.

These projections are derived data and
are not the authoritative source of truth.

Business commands validate aggregate state
and expected versions before appending events.

Ticket uniqueness constraints must be enforced
atomically during issuance.

The initial implementation maintains these
local projections in the same transaction
as the corresponding Event Store append.

## 7. Payment Service Data Model

Database: payment_db.

### 7.1. Payment

| Attribute | Java Type | Constraint |
|-----------|-----------|------------|
| id | UUID | Primary key |
| orderId | UUID | Unique external reference |
| eventId | UUID | Required external reference |
| amount | BigDecimal | Non-negative |
| currency | String | Required |
| status | PaymentStatus | Required |
| idempotencyKey | String | Unique |
| providerReference | String | Optional |
| failureReason | String | Optional |
| version | long | Non-negative |
| createdAt | Instant | Required |
| updatedAt | Instant | Required |

PaymentStatus:

- PENDING
- PROCESSING
- SUCCEEDED
- FAILED
- UNKNOWN
- PARTIALLY_REFUNDED
- REFUNDED

The initial implementation supports one logical
payment operation per order.

Retries reuse the same payment idempotency key.

A timeout must not automatically change
the payment status to FAILED.

Payment Service reconciles uncertain
operations with the payment provider.

### 7.2. Refund

| Attribute | Java Type | Constraint |
|-----------|-----------|------------|
| id | UUID | Primary key |
| paymentId | UUID | Foreign key to payments |
| amount | BigDecimal | Strictly positive |
| status | RefundStatus | Required |
| reason | String | Required |
| idempotencyKey | String | Unique |
| providerReference | String | Optional |
| failureReason | String | Optional |
| version | long | Non-negative |
| createdAt | Instant | Required |
| updatedAt | Instant | Required |

RefundStatus:

- PENDING
- PROCESSING
- SUCCEEDED
- FAILED
- UNKNOWN

The sum of successful, pending, processing
and uncertain refund amounts must not
exceed the captured payment amount.

Refund operations must be protected against
concurrent and duplicate requests.

Refund retries reuse the original
refund idempotency key.

### 7.3. Relationships

- Payment 1 to 0..* Refund.
- Order 1 to 0..1 Payment in the initial scope.

The order relationship is an external reference.

### 7.4. Tables

- payments
- refunds
- outbox_events
- processed_messages

### 7.5. Persistence Justification

State-based persistence is selected for payment
and refund records.

Durable payment states, provider references,
idempotency keys and reconciliation mechanisms
support reliable external payment integration.

External provider calls are not part of
a local PostgreSQL ACID transaction.

Provider-level idempotency and recovery
are therefore required.

## 8. Query Service Data Model

Database: query_db.

Query Service maintains optimized read models.

It does not own authoritative business state.

### 8.1. EventSalesSummary

| Attribute | Java Type |
|-----------|-----------|
| eventId | UUID |
| organizerId | UUID |
| eventName | String |
| eventStatus | String |
| totalCapacity | int |
| availableSeats | int |
| reservedSeats | int |
| ticketsSold | int |
| ticketsIssued | int |
| ticketsCheckedIn | int |
| ticketsCancelled | int |
| totalRevenue | BigDecimal |
| totalRefunded | BigDecimal |
| currency | String |
| updatedAt | Instant |

The eventId is the primary key.

Net revenue:

totalRevenue - totalRefunded

The read model is optimized for organizer
dashboard queries.

It is eventually consistent.

It must not be used as the authoritative
source for reservation or payment decisions.

### 8.2. TicketTypeInventoryProjection

| Attribute | Java Type |
|-----------|-----------|
| ticketTypeId | UUID |
| eventId | UUID |
| capacity | int |
| availableQuantity | int |
| reservedQuantity | int |
| soldQuantity | int |
| inventoryVersion | long |
| updatedAt | Instant |

The ticketTypeId is the primary key.

This projection stores the latest known
inventory state of each ticket type.

Inventory events contain the authoritative
quantities and inventory version.

Older inventory versions must not overwrite
newer projection values.

Event-level inventory statistics are
calculated from ticket type projections.

### 8.3. ProjectionEventLog

| Attribute | PostgreSQL Type |
|-----------|-----------------|
| event_id | UUID |
| aggregate_id | UUID |
| aggregate_type | VARCHAR(100) |
| aggregate_version | BIGINT |
| event_type | VARCHAR(100) |
| schema_version | INTEGER |
| producer | VARCHAR(100) |
| correlation_id | UUID |
| causation_id | UUID |
| payload | JSONB |
| received_sequence | BIGINT |
| occurred_at | TIMESTAMPTZ |
| received_at | TIMESTAMPTZ |

The event_id is the primary key.

The received_sequence is a unique local
sequence generated by PostgreSQL.

Relevant events are stored durably before
their broker deliveries are acknowledged.

Projection processing must be idempotent.

Received sequence represents local reception
order, not a global business event order.

Projection handlers must handle required
aggregate ordering and delayed events.

### 8.4. Projection Update Rules

| Integration Event | Projection Effect |
|-------------------|-------------------|
| EventCreated | Initialize event information |
| EventUpdated | Update event information |
| EventPublished | Update event status |
| EventSuspended | Update event status |
| EventCancelled | Update event status |
| TicketTypeCreated | Initialize ticket type inventory |
| TicketTypeUpdated | Update ticket type inventory |
| SeatsReserved | Update inventory quantities |
| ReservationConfirmed | Update confirmed inventory |
| SeatsReleased | Update released capacity |
| ReservationExpired | Update released capacity |
| SoldSeatsRestored | Update restored inventory |
| PaymentSucceeded | Increase captured revenue |
| RefundSucceeded | Increase refunded amount |
| TicketIssued | Increase issued ticket count |
| TicketCheckedIn | Increase check-in count |
| TicketCancelled | Increase cancelled ticket count |

Revenue is updated from PaymentSucceeded.

Refunded amounts are updated from RefundSucceeded.

OrderConfirmed and OrderRefunded must not
count the same financial operation again.

Inventory statistics are derived from
authoritative Event Service inventory events.

### 8.5. Projection Rebuilding

1. Pause or coordinate live projection updates.
2. Clear or recreate the target read models.
3. Read historical projection events.
4. Apply events using the required ordering rules.
5. Rebuild ticket type inventory projections.
6. Rebuild event sales summaries.
7. Process remaining events.
8. Resume normal projection processing.

The durable projection event log is preserved
during reconstruction.

Replay uses an isolated projection processing
context so previously processed live message
identifiers do not prevent reconstruction.

The rebuilt statistics must match the
original statistics for the same event history.

Replay must not trigger external side effects.

### 8.6. Tables

- event_sales_summary
- ticket_type_inventory_projection
- projection_event_log
- processed_messages

## 9. Supabase BaaS Data Model

### 9.1. UserProfile

| Attribute | Type |
|-----------|------|
| id | UUID |
| fullName | String |
| role | Role |
| blocked | boolean |
| createdAt | Instant |
| updatedAt | Instant |

Role:

- ATTENDEE
- ORGANIZER
- ADMIN

The profile identifier corresponds to
the Supabase Auth user identifier.

Authentication credentials are managed
by Supabase Auth.

Users cannot modify their own privileged
role or blocked status.

Row Level Security policies and trusted
administrative operations protect profile data.

### 9.2. Storage Buckets

| Bucket | Purpose | Access |
|--------|---------|--------|
| event-images | Event images | Controlled public read |
| tickets | Ticket PDF documents | Private |

Ticket documents are accessed only
after authorization checks.

The FaaS function uses a stable document
path based on the ticket identifier.

Repeated function execution must not
create duplicate business tickets.

## 10. Transactional Outbox

The following services maintain outbox tables:

- Event Service.
- Booking Service.
- Payment Service.

The Transactional Outbox supports reliable
publication of commands and integration events.

### 10.1. Supported Exchanges

| Exchange | Purpose |
|----------|---------|
| eventhub.commands | Distributed business commands |
| eventhub.events | Domain and integration events |

The eventhub.dlx exchange is used by RabbitMQ
for dead letter routing.

It is not the normal destination for
business outbox publication.

### 10.2. Outbox Data Structure

| Column | PostgreSQL Type | Description |
|--------|-----------------|-------------|
| id | UUID | Unique message identifier |
| aggregate_id | UUID | Related aggregate |
| exchange_name | VARCHAR(100) | Destination exchange |
| message_type | VARCHAR(100) | Command or event name |
| message_kind | VARCHAR(20) | COMMAND or EVENT |
| routing_key | VARCHAR(150) | RabbitMQ routing key |
| payload | JSONB | Complete message envelope |
| headers | JSONB | Message and tracing headers |
| status | VARCHAR(30) | Publication status |
| retry_count | INTEGER | Number of retry attempts |
| created_at | TIMESTAMPTZ | Creation timestamp |
| published_at | TIMESTAMPTZ | Publication timestamp |
| next_retry_at | TIMESTAMPTZ | Next retry timestamp |

### 10.3. SQL Definition

```sql
CREATE TABLE outbox_events (
    id UUID PRIMARY KEY,

    aggregate_id UUID NOT NULL,

    exchange_name VARCHAR(100) NOT NULL
        CHECK (
            exchange_name IN (
                'eventhub.commands',
                'eventhub.events'
            )
        ),

    message_type VARCHAR(100) NOT NULL,

    message_kind VARCHAR(20) NOT NULL
        CHECK (
            message_kind IN ('COMMAND', 'EVENT')
        ),

    routing_key VARCHAR(150) NOT NULL,

    payload JSONB NOT NULL,

    headers JSONB,

    status VARCHAR(30) NOT NULL DEFAULT 'PENDING'
        CHECK (
            status IN (
                'PENDING',
                'PUBLISHED',
                'FAILED'
            )
        ),

    retry_count INTEGER NOT NULL DEFAULT 0
        CHECK (retry_count >= 0),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    published_at TIMESTAMPTZ,

    next_retry_at TIMESTAMPTZ,

    CHECK (
        (
            message_kind = 'COMMAND'
            AND exchange_name = 'eventhub.commands'
        )
        OR
        (
            message_kind = 'EVENT'
            AND exchange_name = 'eventhub.events'
        )
    )
);
```

### 10.4. Outbox Status

| Status | Description |
|--------|-------------|
| PENDING | Message waiting for publication or retry |
| PUBLISHED | Message successfully published |
| FAILED | Publication requires controlled recovery |

### 10.5. Outbox Examples

| Message Type | Message Kind | Exchange | Routing Key |
|--------------|--------------|----------|-------------|
| ReserveSeats | COMMAND | eventhub.commands | event.reserve-seats |
| ProcessPayment | COMMAND | eventhub.commands | payment.process |
| SeatsReserved | EVENT | eventhub.events | reservation.held |
| PaymentSucceeded | EVENT | eventhub.events | payment.succeeded |
| TicketIssued | EVENT | eventhub.events | ticket.issued |

### 10.6. Outbox Rules

- Business changes and outgoing messages
  are committed in the same local transaction.
- The outbox identifier matches the messageId
  contained in the message envelope.
- Pending messages are published to the
  exchange specified by exchange_name.
- Messages use their stored routing_key.
- Publication is confirmed by the broker.
- Unroutable messages must be detected.
- Messages are marked as published only
  after successful publication confirmation.
- Failed publications are retried.
- Retries reuse the same message identifier.
- Multiple publisher instances must coordinate
  access to pending messages.
- Consumers must tolerate duplicate delivery.
- Trace context is preserved in message headers.

The initial implementation may use a scheduled
publisher with PostgreSQL row locking.

The exact polling and locking strategy
will be validated during implementation.

### 10.7. Distributed Tracing Headers

The headers JSONB column stores relevant
OpenTelemetry propagation information.

Example:

```json
{
  "traceparent": "00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01"
}
```

The Outbox Publisher restores the stored
trace context when publishing messages.

OpenTelemetry instrumentation creates
or links the corresponding messaging spans.

OpenTelemetry Collector exports traces
to Jaeger.

The trace context is also propagated
to RabbitMQ consumers and the FaaS trigger.

## 11. Idempotent Consumer

### 11.1. Processed Message Structure

| Column | PostgreSQL Type | Description |
|--------|-----------------|-------------|
| message_id | UUID | Processed message identifier |
| consumer_name | VARCHAR(100) | Logical consumer name |
| processed_at | TIMESTAMPTZ | Processing timestamp |

### 11.2. SQL Definition

```sql
CREATE TABLE processed_messages (
    message_id UUID NOT NULL,
    consumer_name VARCHAR(100) NOT NULL,
    processed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    PRIMARY KEY (
        message_id,
        consumer_name
    )
);
```

### 11.3. Processing Rules

1. Receive a RabbitMQ message.
2. Start a local database transaction.
3. Attempt to register the message identifier.
4. Skip processing if already registered.
5. Execute the local business operation.
6. Store outgoing messages in the outbox
   when applicable.
7. Commit the transaction.
8. Acknowledge the broker message.

The processed message registration and
local business changes must be atomic.

If the local transaction fails,
the message registration must also roll back.

External side effects require additional
idempotency and reconciliation mechanisms.

Payment Service must persist a recoverable
payment operation before calling the provider.

FaaS document generation uses a stable
document path and recoverable processing.

## 12. Data Integrity Constraints

| Constraint | Purpose |
|------------|---------|
| Primary keys | Unique entity identification |
| Local foreign keys | Local referential integrity |
| Unique payment order references | One logical payment per order |
| Unique payment keys | Prevent duplicate logical payments |
| Unique refund keys | Prevent duplicate logical refunds |
| Unique ticket codes | Prevent ambiguous ticket validation |
| Unique ticket issuance keys | Prevent duplicate ticket issuance |
| Unique aggregate versions | Prevent conflicting event appends |
| Unique reservation references | Prevent duplicate reservations |
| Unique inventory restoration references | Prevent duplicate capacity restoration |
| Positive quantities | Reject invalid reservations |
| Non-negative inventory | Prevent negative capacity |
| Inventory invariant | Preserve capacity consistency |
| Decimal monetary values | Preserve financial precision |
| Valid outbox exchange and kind | Prevent incorrect message destinations |

Cross-service identifiers are validated
through service contracts and business workflows.

## 13. Indexing Strategy

| Table | Proposed Index |
|-------|----------------|
| events | status, start_date |
| events | city, category |
| events | organizer_id |
| ticket_types | event_id |
| reservations | status, expires_at |
| reservations | order_id, ticket_type_id (unique) |
| inventory_restorations | cancellation_id, ticket_type_id (unique) |
| event_store | aggregate_type, aggregate_id, aggregate_version (unique) |
| saga_instances | status, next_retry_at |
| saga_instances | order_id |
| order_projection | attendee_id, status |
| ticket_projection | order_id |
| ticket_projection | code (unique) |
| ticket_projection | issuance_key (unique) |
| payments | order_id (unique) |
| payments | idempotency_key (unique) |
| refunds | payment_id |
| refunds | idempotency_key (unique) |
| outbox_events | status, next_retry_at |
| event_sales_summary | organizer_id |
| ticket_type_inventory_projection | event_id |
| projection_event_log | received_sequence (unique) |

Indexes will be refined according to
actual query patterns and test results.

Primary key and unique constraints already
create supporting indexes in PostgreSQL.

## 14. Concurrency Strategy

Event Service uses atomic inventory updates
and local database transactions.

Reservation expiration and payment initiation
use protected state transitions.

Inventory restoration operations are idempotent.

Booking Service uses optimistic concurrency
through expected aggregate versions.

Ticket check-in validates aggregate state
and appends a TicketCheckedIn event using
the expected aggregate version.

Saga instances use protected state transitions
and version checks.

Payment Service uses durable idempotency
keys and protected payment state transitions.

Query Service uses idempotent projection
handlers and event ordering controls.

Inventory projection updates use the
authoritative inventory version.

## 15. Security and Data Protection

- Each microservice uses isolated database credentials.
- Database secrets are configured through environment variables.
- Sensitive credentials are not committed to Git.
- Private ticket documents require authorization.
- User information is restricted to authorized operations.
- Payment card information is not stored.
- Personal information is minimized in domain events.
- Sensitive information is excluded from logs and traces.
- Ticket verification codes are protected.
- Broker access is restricted to authorized components.
- Event history retention must consider data protection requirements.

## 16. Data Migration Strategy

Database schemas will be managed through
version-controlled Flyway migrations.

Each service maintains its own migrations.

Proposed migration directory:

src/main/resources/db/migration/

Example migration names:

- V1__create_initial_schema.sql
- V2__create_outbox_tables.sql
- V3__add_business_constraints.sql
- V4__add_indexes.sql

Schema changes must preserve compatibility
with existing data and historical events.

Event schema evolution is managed separately
from database schema migration.

## 17. Data Model Validation

The data model will be validated through:

- Entity and value object unit tests.
- Database integration tests.
- Constraint validation tests.
- Concurrent reservation tests.
- Reservation expiration and payment race tests.
- Duplicate payment tests.
- Duplicate refund tests.
- Duplicate inventory restoration tests.
- Concurrent ticket check-in tests.
- Aggregate version conflict tests.
- Saga recovery tests.
- Event replay tests.
- CQRS projection reconstruction tests.
- Stale inventory event tests.
- Transactional Outbox recovery tests.
- Duplicate message processing tests.
- Distributed tracing validation with Jaeger.

## 18. Database Tables Summary

### event_db

- events
- ticket_types
- reservations
- inventory_restorations
- outbox_events
- processed_messages

### booking_db

- event_store
- saga_instances
- order_projection
- ticket_projection
- outbox_events
- processed_messages

### payment_db

- payments
- refunds
- outbox_events
- processed_messages

### query_db

- event_sales_summary
- ticket_type_inventory_projection
- projection_event_log
- processed_messages

### Supabase

- Auth users (managed by Supabase)
- profiles
- event-images storage bucket
- tickets storage bucket

## 19. Conclusion

The EventHub data model combines state-based
persistence, Event Sourcing and CQRS projections.

Database ownership preserves service autonomy.

Transactional Outbox supports reliable
command and event publication through RabbitMQ.

Idempotent consumers, local transactions,
optimistic concurrency and Saga orchestration
support distributed consistency.

OpenTelemetry context propagation through
message headers enables distributed tracing
with Jaeger.

The proposed model will be refined during
implementation and automated validation.
