
# ADR-007 — Event Sourcing and CQRS

**Author:** Ichraq Elbouhyaoui
**Status:** Accepted
**Version:** 1.0

## 1. Context

EventHub requires historical visibility
into order and ticket lifecycle changes.

The application must support reconstruction
of business states and reporting projections.

Organizer dashboard queries should not
require direct access to multiple
transactional service databases.

## 2. Alternatives

- Traditional state-based CRUD persistence.
- State-based persistence with audit logs.
- Event Sourcing for all business services.
- Selective Event Sourcing combined with CQRS.

## 3. Decision

EventHub adopts selective Event Sourcing
and CQRS.

Event Sourcing is applied to:

- Order aggregate.
- Ticket aggregate.

The Event Store is implemented in
PostgreSQL within booking_db.

Event Service and Payment Service
use state-based persistence.

Query Service maintains dedicated CQRS
read models in query_db.

## 4. Event Sourcing Strategy

Domain events are immutable and append-only.

Each event contains:

- Event identifier.
- Aggregate identifier.
- Aggregate type.
- Event type.
- Aggregate version.
- Schema version.
- Payload.
- Timestamp.
- Correlation identifier.
- Causation identifier when applicable.

Aggregate state is reconstructed by
replaying its event stream.

Expected aggregate versions protect
against concurrent conflicting updates.

## 5. CQRS Strategy

Query Service consumes integration events
published through RabbitMQ.

It maintains:

- event_sales_summary
- ticket_type_inventory_projection
- projection_event_log

The durable projection event log
supports read model reconstruction.

Booking Service also maintains local
order and ticket read projections.

## 6. Justification

Event Sourcing provides a complete
business history and supports state reconstruction.

CQRS separates transactional operations
from optimized reporting queries.

Selective Event Sourcing avoids introducing
unnecessary complexity into services
that do not require full event history.

PostgreSQL provides durable event storage
and transactional append operations.

RabbitMQ is used for event transportation,
not as the permanent Event Store.

## 7. Consequences

Positive consequences:

- Historical business traceability.
- Aggregate state reconstruction.
- Optimized reporting queries.
- Rebuildable projections.
- Independent evolution of read models.

Negative consequences:

- Event schema evolution complexity.
- Additional projection logic.
- Eventual consistency.
- Event ordering requirements.
- Increased testing effort.

## 8. Mitigation

- Maintain aggregate and schema versions.
- Preserve historical event formats.
- Use idempotent projection handlers.
- Detect stale inventory updates.
- Store relevant projection events durably.
- Prevent external side effects during replay.

## 9. Validation

- Reconstruct an order from stored events.
- Reconstruct a ticket from stored events.
- Reject conflicting aggregate versions.
- Rebuild organizer dashboard projections.
- Verify identical reconstructed statistics.
- Ensure replay does not trigger payments,
  refunds or notifications.

## 10. Related Documents

- docs/data-model.md
- docs/event-catalog.md
- docs/architecture.md
