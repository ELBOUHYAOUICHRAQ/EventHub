
# ADR-001 — Microservices and Hexagonal Architecture

**Author:** Ichraq Elbouhyaoui
**Status:** Accepted
**Version:** 1.0

## 1. Context

EventHub is a cloud-native event booking platform
that includes event management, ticket reservations,
payments, ticket issuance and reporting.

These business capabilities have different
responsibilities, consistency requirements
and scalability needs.

The architecture must support distributed
communication, independent business components
and maintainable domain logic.

## 2. Alternatives

### Option A — Monolithic Architecture

All business capabilities are implemented
and deployed within a single application.

Advantages:

- Simple deployment.
- Simple local transactions.
- Reduced operational complexity.

Disadvantages:

- Limited independent scalability.
- Global deployment for application changes.
- Potential coupling between business modules.

### Option B — Modular Monolith

Business capabilities are separated into modules
but deployed within a single application.

Advantages:

- Clear internal module boundaries.
- Simpler operations than microservices.
- Easier local transaction management.

Disadvantages:

- Shared deployment lifecycle.
- Limited independent service scalability.

### Option C — Microservices with Hexagonal Architecture

Business capabilities are implemented
as independent services.

Each service separates its business logic
from technical infrastructure using ports
and adapters.

## 3. Decision

EventHub adopts four business microservices:

- Event Service.
- Booking Service.
- Payment Service.
- Query Service.

Spring Cloud Gateway provides a unified
entry point for client requests.

Each business service follows Hexagonal Architecture.

Orders and tickets are grouped within Booking Service
but remain separate domain aggregates.

## 4. Justification

Microservices provide clear business boundaries
and support independent development, deployment
and scalability.

Payment Service isolates external payment
provider dependencies.

Event Service independently manages ticket inventory.

Query Service isolates reporting workloads
from transactional business operations.

Hexagonal Architecture keeps business logic
independent of Spring Boot, PostgreSQL,
RabbitMQ and external APIs.

Grouping orders and tickets reduces distributed
communication complexity within the individual
project's 15-day development schedule.

## 5. Consequences

Positive consequences:

- Clear business responsibilities.
- Independent service evolution.
- Improved domain testability.
- Replaceable infrastructure adapters.
- Potential failure isolation.
- Independent service scalability.

Negative consequences:

- Distributed transaction complexity.
- Network communication overhead.
- Additional integration tests.
- More complex deployment and monitoring.
- Additional ports, adapters and mappings.

## 6. Mitigation

- Use Docker Compose for local execution.
- Use Saga for distributed transactions.
- Use RabbitMQ for asynchronous communication.
- Use OpenTelemetry and Jaeger for tracing.
- Keep the number of business services limited.

## 7. Validation

- Each service can be built independently.
- Each service owns its database.
- Domain unit tests run without infrastructure.
- Service communication uses explicit contracts.
- The application supports end-to-end booking.

## 8. Related Documents

- docs/architecture.md
- docs/data-model.md
- docs/requirements.md
