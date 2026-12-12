
# ADR-006 — Distributed Consistency

**Author:** Ichraq Elbouhyaoui
**Status:** Accepted
**Version:** 1.0

## 1. Context

EventHub booking operations involve multiple
microservices with independent databases.

A successful booking requires:

- Ticket inventory reservation.
- Payment processing.
- Reservation confirmation.
- Order confirmation.
- Ticket issuance.

A single local database transaction cannot
cover all these distributed operations.

Message loss, duplicate delivery and
external provider failures must be handled.

## 2. Alternatives

- Distributed transactions using Two-Phase Commit.
- Saga Choreography.
- Saga Orchestration.
- Independent operations without coordination.

## 3. Decision

EventHub adopts:

- Saga Orchestration.
- Transactional Outbox.
- Idempotent Consumers.
- Local ACID transactions.
- Optimistic concurrency control.
- Provider-level payment idempotency.

Booking Service acts as the Saga orchestrator.

Saga state is persisted in saga_instances.

Outgoing commands and integration events
are stored in outbox_events.

Processed message identifiers are recorded
in processed_messages.

## 4. Successful Booking Workflow

1. Create the order.
2. Publish ReserveSeats.
3. Receive SeatsReserved.
4. Receive the attendee's payment request.
5. Publish StartReservationPayment.
6. Receive ReservationPaymentStarted.
7. Publish ProcessPayment.
8. Receive PaymentSucceeded.
9. Publish ConfirmReservation.
10. Receive ReservationConfirmed.
11. Confirm the order.
12. Issue tickets.

## 5. Compensation Workflow

If payment is definitively rejected:

1. Receive PaymentFailed.
2. Publish ReleaseSeats.
3. Receive SeatsReleased.
4. Record OrderFailed.

If the payment outcome is uncertain,
the payment must be reconciled.

A timeout is not a definitive failure.

If payment succeeds but the reservation
cannot be confirmed, a compensating
refund must be initiated.

## 6. Justification

Saga Orchestration provides explicit
coordination of distributed business steps.

Transactional Outbox prevents the loss
of outgoing messages between local
database commits and broker publication.

Idempotent Consumers prevent duplicate
business effects when messages are redelivered.

Local transactions protect inventory
and business consistency within each service.

## 7. Consequences

Positive consequences:

- Recoverable distributed workflows.
- Explicit compensation handling.
- Reliable message publication.
- Protection against duplicate effects.
- Clear workflow visibility.

Negative consequences:

- Eventual consistency.
- Additional workflow state.
- More complex failure handling.
- Additional database tables.
- Compensation and reconciliation complexity.

## 8. Mitigation

- Persist Saga state durably.
- Use stable message identifiers.
- Use bounded retries.
- Use Dead Letter Queues.
- Use provider-level idempotency keys.
- Protect concurrent state transitions.
- Monitor unresolved workflows.

## 9. Validation

- Successful booking completes correctly.
- Failed payment releases reserved inventory.
- Uncertain payment does not cause duplicate charges.
- Duplicate messages do not issue duplicate tickets.
- Outbox messages survive service interruption.
- Saga workflows can resume after failure.
- Concurrent reservations do not cause overselling.

## 10. Related Documents

- docs/business-rules.md
- docs/data-model.md
- docs/event-catalog.md
- docs/architecture.md
