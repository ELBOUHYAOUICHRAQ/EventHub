
# ADR-002 — RabbitMQ Message Broker

**Author:** Ichraq Elbouhyaoui
**Status:** Accepted
**Version:** 1.0

## 1. Context

EventHub requires asynchronous communication
between independent microservices.

Distributed booking workflows involve
reservation commands, payment processing,
ticket generation and CQRS projections.

The messaging system must support reliable
delivery, routing, acknowledgements and
failure handling.

## 2. Alternatives

### Option A — REST Only

Services communicate exclusively through
synchronous HTTP requests.

Advantages:

- Simple request-response communication.
- Easy API testing.

Disadvantages:

- Stronger temporal coupling.
- Increased dependency on service availability.
- Less suitable for asynchronous workflows.

### Option B — Apache Kafka

Kafka provides distributed event streaming
using topics, partitions and consumer offsets.

Advantages:

- Durable event retention.
- Event replay capabilities.
- High-throughput event processing.

Disadvantages:

- Additional concepts and configuration.
- More operational complexity for the
  selected project scope.

### Option C — RabbitMQ

RabbitMQ provides asynchronous messaging
using exchanges, queues and bindings.

Advantages:

- Flexible message routing.
- Consumer acknowledgements.
- Publisher confirmations.
- Dead letter routing.
- Suitable command and task distribution.

Disadvantages:

- Classic queues do not provide permanent
  historical event storage.
- Duplicate message delivery is possible.

## 3. Decision

EventHub uses RabbitMQ as its message broker.

Three topic exchanges are defined:

- eventhub.commands
- eventhub.events
- eventhub.dlx

Main queues:

- event.queue
- booking.queue
- payment.queue
- query.queue
- ticket-generator.queue
- notification.queue

Each main queue has a corresponding
Dead Letter Queue.

## 4. Justification

RabbitMQ provides flexible routing for
distributed commands and integration events.

It supports Saga orchestration, asynchronous
payment processing, ticket generation,
notifications and CQRS projections.

RabbitMQ is appropriate for the expected
academic project workload and local environment.

Permanent aggregate event history is
stored in PostgreSQL rather than RabbitMQ.

## 5. Consequences

Positive consequences:

- Reduced temporal coupling.
- Flexible message distribution.
- Independent consumer processing.
- Reliable messaging mechanisms.

Negative consequences:

- Eventual consistency.
- Potential duplicate deliveries.
- Message ordering challenges.
- Additional broker configuration.

## 6. Mitigation

- Use Transactional Outbox.
- Use durable queues and persistent messages.
- Enable publisher confirmations.
- Detect unroutable messages.
- Implement idempotent consumers.
- Use bounded retries and Dead Letter Queues.
- Store historical events durably in PostgreSQL.

## 7. Validation

- Commands reach the responsible services.
- Events reach all intended consumers.
- Duplicate messages do not duplicate effects.
- Failed messages reach Dead Letter Queues.
- Pending outbox messages survive service crashes.

## 8. Related Documents

- docs/event-catalog.md
- docs/data-model.md
- docs/architecture.md
