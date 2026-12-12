
# ADR-003 — Hybrid Communication Architecture

**Author:** Ichraq Elbouhyaoui
**Status:** Accepted
**Version:** 1.0

## 1. Context

EventHub microservices must communicate
to exchange information and coordinate
distributed business operations.

Some interactions require immediate responses,
while others involve asynchronous processing
and multiple independent services.

## 2. Alternatives

- Synchronous REST communication only.
- Asynchronous messaging only.
- Hybrid synchronous and asynchronous communication.

## 3. Decision

EventHub adopts a hybrid communication model.

REST is used for:

- Frontend requests through the API Gateway.
- Event search and event details.
- Dashboard queries.
- Retrieval of event and ticket information.
- External payment provider interactions.

RabbitMQ is used for:

- Reservation commands.
- Payment commands and outcomes.
- Saga coordination.
- Compensating operations.
- Ticket document generation.
- CQRS projection updates.
- Notification processing.

## 4. Justification

REST provides a straightforward request-response
model for operations requiring immediate feedback.

RabbitMQ reduces temporal coupling between
services and supports independent processing
of distributed workflows.

The hybrid model avoids forcing every
interaction into a single communication style.

Asynchronous operations may return HTTP 202
Accepted with an operation or order identifier.

The client can retrieve the current
operation status through REST APIs.

## 5. Consequences

Positive consequences:

- Communication adapted to business needs.
- Responsive read operations.
- Reduced coupling for distributed workflows.
- Better support for asynchronous processing.

Negative consequences:

- Multiple communication mechanisms.
- Eventual consistency.
- More complex integration testing.
- Distributed error handling requirements.

## 6. Mitigation

- Document REST APIs using OpenAPI.
- Document message contracts in event-catalog.md.
- Apply HTTP timeouts.
- Use idempotent message processing.
- Propagate OpenTelemetry trace context.
- Use correlation identifiers for business workflows.

## 7. Validation

- REST endpoints return correct responses.
- Asynchronous operations complete independently.
- Clients can retrieve operation status.
- Service failures are handled correctly.
- Distributed workflows are traceable in Jaeger.

## 8. Related Documents

- docs/architecture.md
- docs/event-catalog.md
- docs/slo.md
