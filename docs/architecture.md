
# EventHub — Software Architecture

**Author:** Ichraq Elbouhyaoui
**Project:** Cloud Application Development
**Version:** 1.0
**Status:** Initial design

---

## 1. Introduction

EventHub is a cloud-native event management and ticket
booking platform based on a distributed microservices
architecture.

The architecture addresses the following challenges:

- Concurrent access to limited ticket inventory.
- Distributed transaction consistency.
- External payment provider failures.
- Asynchronous ticket generation and notifications.
- Security and access control.
- Scalability and maintainability.
- Distributed observability.

This document describes the proposed architecture,
service boundaries, communication mechanisms, data
management strategies and architectural decisions.

## 2. Architectural Objectives

The architecture aims to achieve:

- Separation of business responsibilities.
- Independent service development and evolution.
- Database ownership per microservice.
- Prevention of ticket overselling.
- Reliable booking and payment coordination.
- Resilience against external dependency failures.
- Framework-independent business logic.
- Observable distributed workflows.
- Reproducible local execution.

## 3. Architectural Style

EventHub adopts a microservices architecture combined
with Hexagonal Architecture and event-driven communication.

The application contains four business microservices:

1. Event Service.
2. Booking Service.
3. Payment Service.
4. Query Service.

An API Gateway provides a unified entry point.

Non-core capabilities are delegated to BaaS components,
while ticket document generation is implemented as an
event-triggered FaaS function.

## 4. High-Level Architecture

The architecture contains the following layers:

- Presentation layer: Angular.
- Entry point: Spring Cloud Gateway.
- Business layer: Spring Boot microservices.
- Data layer: isolated PostgreSQL databases.
- Messaging layer: RabbitMQ.
- Backend services: Supabase.
- Serverless processing: Ticket Generator FaaS.
- External systems: simulated payment and notification providers.
- Observability: OpenTelemetry, Jaeger, Prometheus and Grafana.

The architecture diagram will be available in:

docs/diagrams/architecture.puml

## 5. Microservice Decomposition

### 5.1. Event Service

Business capability:

Event management and ticket inventory.

Responsibilities:

- Create and update events.
- Manage event publication and moderation.
- Search and filter published events.
- Manage ticket types, prices and capacities.
- Reserve ticket inventory.
- Confirm reservations.
- Release reserved capacity.
- Expire unpaid reservations.
- Prevent ticket overselling.

Main domain entities:

- Event.
- TicketType.
- Reservation.

Database: event_db.

Port: 8081.

The Event Service is the authoritative owner
of event information and ticket inventory.

It uses state-based persistence because event
management and inventory do not require full
Event Sourcing for this project.

### 5.2. Booking Service

Business capability:

Order and ticket lifecycle management.

Responsibilities:

- Create and manage orders.
- Coordinate booking and payment workflows.
- Orchestrate the distributed Saga.
- Store order domain events.
- Reconstruct order state through event replay.
- Issue tickets after successful payment.
- Store ticket domain events.
- Validate ticket codes.
- Prevent duplicate ticket check-in.
- Coordinate cancellations and refunds.
- Trigger ticket document generation.

Main domain entities:

- Order.
- OrderItem.
- Ticket.
- SagaInstance.
- DomainEvent.

Database: booking_db.

Port: 8082.

Orders and tickets are grouped within Booking Service
to reduce distributed communication complexity.

They remain separate domain aggregates with independent
event streams and lifecycle rules.

### 5.3. Payment Service

Business capability:

Payment processing and refunds.

Responsibilities:

- Process payment requests.
- Communicate with the simulated payment provider.
- Handle payment success, rejection and timeout.
- Manage payment idempotency.
- Reconcile uncertain payment outcomes.
- Process refunds.
- Apply resilience mechanisms.
- Publish payment and refund outcomes.

Main domain entities:

- Payment.
- Refund.

Database: payment_db.

Port: 8083.

Payment Service isolates external provider dependencies
from the booking domain.

It uses state-based persistence with durable payment
records and unique idempotency keys.

### 5.4. Query Service

Business capability:

Reporting and organizer analytics.

Responsibilities:

- Consume relevant business events.
- Maintain CQRS read models.
- Calculate ticket sales.
- Calculate remaining capacity.
- Calculate revenue and refunds.
- Provide organizer dashboard APIs.
- Rebuild read models through event replay.

Main read models:

- EventSalesSummary.
- ProjectionEvent.

Database: query_db.

Port: 8084.

Query Service does not modify the authoritative
business state of other services.

Its projections are eventually consistent.

## 6. API Gateway

Spring Cloud Gateway provides the unified
entry point for client requests.

Responsibilities:

- Route requests to the appropriate microservice.
- Validate authentication tokens.
- Apply cross-cutting request filters.
- Propagate distributed tracing context.
- Provide consistent handling of routing errors.

The gateway does not contain business logic.

Business services remain responsible for
authorization and resource ownership validation.

### Planned Routes

| Route | Destination |
|-------|-------------|
| /api/events/** | Event Service |
| /api/orders/** | Booking Service |
| /api/tickets/** | Booking Service |
| /api/payments/** | Payment Service |
| /api/dashboard/** | Query Service |
| /api/admin/events/** | Event Service |

Internal service operations must not be exposed
unnecessarily through public gateway routes.

## 7. Hexagonal Architecture

Each business microservice follows
Hexagonal Architecture.

### 7.1. Domain Layer

The domain contains:

- Entities.
- Aggregates.
- Value objects.
- Domain events.
- Business rules.
- Domain exceptions.
- Domain services.

The domain is implemented using pure Java.

It does not depend on Spring Boot, JPA,
RabbitMQ, PostgreSQL or external APIs.

### 7.2. Application Layer

The application layer contains:

- Use cases.
- Input ports.
- Output ports.
- Application services.
- Workflow coordination.

It coordinates domain operations without
depending directly on infrastructure adapters.

### 7.3. Inbound Adapters

Inbound adapters translate external requests
into application use case invocations.

Examples:

- REST controllers.
- RabbitMQ consumers.
- Scheduled task adapters.

### 7.4. Outbound Adapters

Outbound adapters implement the output ports
defined by the application.

Examples:

- PostgreSQL repositories.
- RabbitMQ publishers.
- External HTTP clients.
- Supabase Storage clients.
- Payment provider adapters.

### 7.5. Dependency Rule

Source code dependencies point inward.

Infrastructure depends on Application and Domain.

Application depends on Domain.

Domain does not depend on Infrastructure.

Dependency inversion is used to isolate
business logic from technical implementations.

### 7.6. Benefits

- Independent domain testing.
- Improved maintainability.
- Replaceable infrastructure adapters.
- Separation of business and technical concerns.
- Support for SOLID principles.

## 8. Database per Service

Each business microservice owns its database.

| Service | Database | Persistence Strategy |
|---------|----------|----------------------|
| Event Service | event_db | State-based persistence |
| Booking Service | booking_db | Event Sourcing and read projections |
| Payment Service | payment_db | State-based persistence |
| Query Service | query_db | CQRS read models |

For local execution, a single PostgreSQL instance
hosts four isolated logical databases.

Each service uses separate database credentials.

A microservice cannot directly access or modify
another microservice's database.

Cross-service relationships are represented
using identifiers rather than database foreign keys.

Cross-service information is obtained through
REST APIs or asynchronous messages.

## 9. Communication Architecture

### 9.1. Synchronous Communication

REST is used when an immediate response is required.

Examples:

- Frontend requests.
- Event search.
- Event detail retrieval.
- Dashboard queries.
- External payment provider calls.

Advantages:

- Simple request-response interaction.
- Immediate feedback.
- Easy API documentation and testing.

Limitations:

- Temporal coupling.
- Network latency.
- Dependency availability requirements.

### 9.2. Asynchronous Communication

RabbitMQ is used for distributed commands
and business events.

Examples:

- ReserveSeats.
- ReleaseSeats.
- PaymentRequested.
- PaymentSucceeded.
- OrderConfirmed.
- TicketIssued.
- RefundSucceeded.

Advantages:

- Reduced temporal coupling.
- Independent message processing.
- Support for distributed workflows.
- Asynchronous notification and document generation.

Limitations:

- Eventual consistency.
- Duplicate message delivery.
- Message ordering challenges.
- Additional monitoring requirements.


### 9.3. Messaging Topology

EventHub uses RabbitMQ to support asynchronous
communication between microservices.

Commands and domain events are published through
separate exchanges to distinguish business requests
from completed business operations.

#### Exchanges

| Exchange | Type | Responsibility |
|----------|------|----------------|
| eventhub.commands | Topic | Distributed business commands |
| eventhub.events | Topic | Domain and integration events |
| eventhub.dlx | Topic | Dead letter message routing |

Commands are directed to the services responsible
for executing the requested business operations.

Domain events are distributed to interested
consumers according to their queue bindings.

#### Main Queues

| Queue | Responsible Consumer |
|-------|----------------------|
| event.queue | Event Service |
| booking.queue | Booking Service |
| payment.queue | Payment Service |
| query.queue | Query Service |
| ticket-generator.queue | FaaS Trigger |
| notification.queue | Notification Adapter |

Each queue receives messages according to
its configured exchange bindings.

#### Command Routing

| Command | Routing Key | Destination Queue |
|---------|-------------|-------------------|
| ReserveSeats | event.reserve-seats | event.queue |
| StartReservationPayment | event.start-payment | event.queue |
| ConfirmReservation | event.confirm-reservation | event.queue |
| ReleaseSeats | event.release-seats | event.queue |
| RestoreSoldSeats | event.restore-sold-seats | event.queue |
| ProcessPayment | payment.process | payment.queue |
| ReconcilePayment | payment.reconcile | payment.queue |
| ProcessRefund | payment.refund | payment.queue |
| ReconcileRefund | payment.reconcile-refund | payment.queue |

All commands are published through
the eventhub.commands exchange.

#### Event Routing

| Event | Routing Key | Interested Consumers |
|-------|-------------|----------------------|
| SeatsReserved | reservation.held | Booking, Query |
| ReservationPaymentStarted | reservation.payment-started | Booking |
| ReservationConfirmed | reservation.confirmed | Booking, Query |
| ReservationExpired | reservation.expired | Booking, Query |
| SeatsReleased | reservation.released | Booking, Query |
| PaymentSucceeded | payment.succeeded | Booking, Query |
| PaymentFailed | payment.failed | Booking |
| PaymentUnknown | payment.unknown | Booking |
| OrderConfirmed | order.confirmed | Query, Notification |
| TicketIssued | ticket.issued | Query, FaaS |
| TicketDocumentGenerated | ticket.document.generated | Booking |
| TicketCheckedIn | ticket.checked-in | Query |
| RefundSucceeded | refund.succeeded | Booking, Query |
| EventCancelled | event.cancelled | Booking, Query, Notification |

All integration events are published through
the eventhub.events exchange.

The complete command and event catalog is
defined in docs/event-catalog.md.

#### Dead Letter Queues

| Main Queue | Dead Letter Queue |
|------------|-------------------|
| event.queue | event.dlq |
| booking.queue | booking.dlq |
| payment.queue | payment.dlq |
| query.queue | query.dlq |
| ticket-generator.queue | ticket-generator.dlq |
| notification.queue | notification.dlq |

Messages that cannot be processed successfully
after the configured retry policy are routed
through the eventhub.dlx exchange.

Dead letter messages can be inspected and
reprocessed through controlled recovery operations.

#### Message Reliability

The messaging architecture uses:

- Durable exchanges and queues.
- Persistent messages.
- Publisher confirmations.
- Detection of unroutable messages.
- Consumer acknowledgements.
- Transactional Outbox.
- Idempotent consumers.
- Bounded retries with exponential backoff.
- Dead Letter Queues.

The system targets at-least-once message delivery.

Consumers must tolerate duplicate messages
without producing duplicate business effects.

#### Message Metadata

Messages contain:

- Unique message identifiers.
- Message types.
- Message kinds: COMMAND or EVENT.
- Aggregate identifiers.
- Aggregate versions when applicable.
- Schema versions.
- Correlation identifiers.
- Causation identifiers.
- Producer identifiers.
- UTC timestamps.
- JSON payloads.

#### Distributed Tracing

OpenTelemetry trace context is propagated
through RabbitMQ message headers.

The Transactional Outbox preserves the
trace context during delayed publication.

The following W3C Trace Context headers
are propagated where applicable:

- traceparent
- tracestate

OpenTelemetry Collector exports distributed
traces to Jaeger.

This enables the analysis of distributed
booking, payment and ticket generation workflows.

#### Architectural Justification

Separating commands and events improves
message contract clarity and routing organization.

Commands coordinate distributed business operations.

Events notify interested consumers about
completed business operations.

This topology supports Saga orchestration,
Event Sourcing, CQRS projections, asynchronous
ticket generation and notification processing.


## 10. Data Consistency

### 10.1. Local Transactions

Each microservice uses local database transactions.

Inventory updates and reservation creation must
be performed atomically within Event Service.

Database constraints and conditional updates
prevent negative inventory and overselling.

### 10.2. Distributed Transactions

Distributed operations are coordinated through
the Saga Pattern.

Booking Service acts as the Saga orchestrator.

Each Saga step performs a local transaction
and communicates its outcome.

Failures trigger compensating operations.

The architecture uses eventual consistency
rather than distributed ACID transactions.

### 10.3. Transactional Outbox

Business changes and outgoing messages are
stored within the same local database transaction.

An outbox publisher delivers pending messages
to RabbitMQ.

Messages are marked as published only after
broker confirmation.

Duplicate publication remains possible.

Therefore, consumers must be idempotent.

### 10.4. Idempotent Consumers

Consumers track processed message identifiers
or enforce equivalent business uniqueness constraints.

Message processing and local state changes
must be committed atomically where applicable.

Repeated messages must not cause:

- Duplicate payments.
- Duplicate tickets.
- Duplicate refunds.
- Multiple inventory releases.
- Incorrect dashboard statistics.

## 11. Event Sourcing

Event Sourcing is used for Order and Ticket aggregates.

Instead of storing only their current state,
the system stores their complete domain event history.

Examples of order events:

- OrderCreated.
- SeatsReserved.
- PaymentRequested.
- PaymentSucceeded.
- OrderConfirmed.
- OrderFailed.
- OrderCancelled.

Examples of ticket events:

- TicketIssued.
- TicketDocumentGenerated.
- TicketCheckedIn.
- TicketCancelled.

The Event Store is the authoritative source
of truth for these aggregates.

Aggregate state is reconstructed by replaying
events in aggregate version order.

Each stored event contains:

- Event ID.
- Aggregate ID.
- Aggregate type.
- Event type.
- Aggregate version.
- Schema version.
- Payload.
- Timestamp.

Optimistic concurrency control prevents
conflicting aggregate updates.

Event schema versioning supports the evolution
of event contracts.

Historical event replay must not trigger
external payments, refunds or notifications.

## 12. CQRS Architecture

Command Query Responsibility Segregation
separates write operations from read operations.

### Command Side

Event Service, Booking Service and Payment Service
execute business operations and publish events.

### Query Side

Query Service consumes relevant events and
maintains optimized read models.

The organizer dashboard includes:

- Total capacity.
- Available seats.
- Reserved seats.
- Tickets sold.
- Tickets checked in.
- Total revenue.
- Total refunded amount.

A durable projection event log allows the
read model to be rebuilt through event replay.

RabbitMQ is not used as the permanent
historical event store.

Projection rebuilding must handle duplicate
events and preserve required event ordering.

## 13. Saga Orchestration

Booking Service coordinates the booking Saga.

### 13.1. Successful Workflow

1. Create an order.
2. Request ticket reservation.
3. Reserve inventory.
4. Confirm that the reservation is active.
5. Request payment.
6. Process payment.
7. Receive PaymentSucceeded.
8. Confirm reserved inventory.
9. Confirm the order.
10. Issue tickets.
11. Trigger ticket document generation.
12. Update read models.
13. Send confirmation notifications.

### 13.2. Payment Failure

1. Receive PaymentFailed.
2. Request inventory release.
3. Release reserved inventory.
4. Record the order failure.
5. Notify the attendee.

### 13.3. Payment Timeout

A timeout does not automatically indicate
that a payment has failed.

The payment remains uncertain until
reconciliation with the provider.

The Saga confirms, compensates or refunds
the operation according to the final outcome.

### 13.4. Cancellation

Cancellation triggers the appropriate refund
policy, ticket invalidation and inventory
adjustments when applicable.

Saga state is persisted to support recovery
after service interruption.

## 14. Backend-as-a-Service

EventHub proposes three BaaS capabilities
provided by Supabase.

### 14.1. Supabase Auth

Responsibilities:

- User registration.
- User authentication.
- JWT issuance.
- Identity management.

### 14.2. Supabase Database

Responsibilities:

- User profiles.
- User preferences.
- Non-core user information.

### 14.3. Supabase Storage

Responsibilities:

- Event image storage.
- Ticket PDF storage.
- Controlled file access.

Ticket documents are stored in a private bucket.

Access is restricted to authorized users.

### 14.4. Justification

Authentication, profile management and file
storage are supporting capabilities rather
than the core booking domain.

Delegating them reduces development effort
and avoids implementing unnecessary services.

The acceptance of these three capabilities
as three BaaS requirements must be confirmed.

## 15. Function-as-a-Service

The Ticket Generator is an event-triggered
serverless function.

Input event:

TicketIssued.

Responsibilities:

1. Receive the ticket information.
2. Generate a QR code.
3. Generate a PDF document.
4. Upload the document to Supabase Storage.
5. Publish TicketDocumentGenerated.

The function is stateless and short-lived.

A RabbitMQ event trigger invokes the function
through a compatible FaaS runtime.

The function must be idempotent.

Ticket identity and validity remain the
responsibility of Booking Service.

The exact FaaS runtime will be selected
and validated during project initialization.

## 16. Resilience Architecture

Resilience4j is used to protect external
service interactions.

| Pattern | Application |
|---------|-------------|
| Timeout | Limit external provider response time |
| Retry | Retry transient failures |
| Exponential Backoff | Space retry attempts progressively |
| Circuit Breaker | Prevent repeated calls to failing dependencies |
| Fallback | Return controlled unavailable or pending outcomes |
| Dead Letter Queue | Isolate repeatedly failing messages |

Payment retries must reuse the same
idempotency key.

A provider timeout must not be interpreted
as a definitive payment rejection.

## 17. Security Architecture

Security is based on authentication,
authorization and resource ownership.

### Authentication

Supabase Auth issues JWT access tokens.

Spring Security validates token signatures,
expiration and expected token claims.

### Authorization

Role-based access control uses:

- ATTENDEE.
- ORGANIZER.
- ADMIN.

Each service enforces its business permissions.

Organizers can only manage their own events.

Attendees can only access their own orders
and private ticket documents.

Blocked accounts cannot perform protected operations.

### Additional Security Measures

- Input validation.
- Server-side price calculation.
- Private ticket storage.
- Environment-based secret configuration.
- Protected management endpoints.
- No sensitive data in application logs.
- Restricted internal service endpoints.

## 18. Observability Architecture

EventHub uses OpenTelemetry, Jaeger,
Prometheus and Grafana.

### 18.1. Structured Logging

Services produce structured JSON logs
and write them to standard output.

Logs include appropriate fields such as:

- Timestamp.
- Service name.
- Log level.
- Trace ID.
- Correlation ID.
- Order ID when relevant.

Passwords, tokens and sensitive personal
information must not be logged.

### 18.2. Metrics

Micrometer instruments Spring Boot services.

Spring Boot Actuator exposes health and
metrics endpoints.

Prometheus collects application metrics.

Grafana visualizes metrics and SLO results.

### 18.3. Distributed Tracing

OpenTelemetry instruments the services
and propagates distributed trace context.

OpenTelemetry Collector receives and
exports traces to Jaeger.

Jaeger stores and visualizes distributed traces.

Trace context is propagated through:

- HTTP request headers.
- RabbitMQ message headers.
- Outbox message publication.
- FaaS invocation.

A complete booking must be traceable
from the API Gateway to the FaaS function.

### 18.4. Service Level Objectives

The main SLOs concern:

- Booking success rate.
- Booking P95 latency.
- Payment success rate.
- Payment P95 latency.

Detailed objectives and measurement
methods are defined in docs/slo.md.

## 19. Design Patterns

| Pattern | Application | Justification |
|---------|-------------|---------------|
| Strategy | Refund policies | Replaceable refund calculations |
| Adapter | External payment provider | Isolate provider-specific integration |
| Repository | Aggregate persistence | Separate persistence from business logic |
| Factory | Ticket creation | Centralize valid ticket construction |

Additional architectural patterns:

- API Gateway.
- Database per Service.
- Hexagonal Architecture.
- Saga Orchestration.
- Event Sourcing.
- CQRS.
- Transactional Outbox.
- Idempotent Consumer.
- Circuit Breaker.

Patterns are applied only when they solve
an identifiable architectural or business problem.

## 20. Technology Stack

| Component | Technology | Justification |
|-----------|------------|---------------|
| Backend | Java 17 | Stable language and strong typing |
| Framework | Spring Boot | REST, security, integration and testing |
| Frontend | Angular | Modular component-based user interfaces |
| Gateway | Spring Cloud Gateway | Unified entry point and routing |
| Database | PostgreSQL | ACID transactions and JSONB event storage |
| Message Broker | RabbitMQ | Asynchronous messaging and routing |
| Authentication | Supabase Auth | Delegated identity management |
| Profile Database | Supabase Database | Managed non-core data |
| File Storage | Supabase Storage | Managed document storage |
| FaaS | Event-driven function | Short-lived ticket document generation |
| Resilience | Resilience4j | Timeout, retry and circuit breaker |
| Metrics | Micrometer and Prometheus | Application performance measurement |
| Tracing | OpenTelemetry and Jaeger | Distributed trace analysis |
| Monitoring | Grafana | Metrics and SLO visualization |
| API Documentation | OpenAPI and Swagger | Documented service contracts |
| Testing | JUnit, Mockito, Testcontainers | Domain and integration validation |
| Local Execution | Docker Compose | Reproducible local environment |
| Version Control | Git and GitHub | Source code and documentation history |

## 21. Local Service Ports

| Component | Port |
|-----------|------|
| Angular Frontend | 4200 |
| API Gateway | 8080 |
| Event Service | 8081 |
| Booking Service | 8082 |
| Payment Service | 8083 |
| Query Service | 8084 |
| Mock Payment Provider | 8090 |
| PostgreSQL | 5432 |
| RabbitMQ AMQP | 5672 |
| RabbitMQ Management | 15672 |
| Jaeger UI | 16686 |
| OpenTelemetry Collector gRPC | 4317 |
| OpenTelemetry Collector HTTP | 4318 |
| Prometheus | 9090 |
| Grafana | 3000 |

These ports are proposed for local development.

Only required ports will be published
on the host machine.

Internal containers communicate through
Docker network service names.

## 22. Twelve-Factor App

EventHub follows the Twelve-Factor App principles.

| Factor | Application |
|--------|-------------|
| Codebase | Version-controlled monorepo |
| Dependencies | Explicit Maven and npm dependencies |
| Config | Environment variables |
| Backing Services | Configurable PostgreSQL, RabbitMQ and BaaS |
| Build, Release, Run | Separate build and runtime configuration |
| Processes | Stateless application instances |
| Port Binding | Services expose configured ports |
| Concurrency | Horizontal service replication |
| Disposability | Graceful startup and shutdown |
| Dev/Prod Parity | Consistent runtime dependencies |
| Logs | Logs written to standard output |
| Admin Processes | Database migration, seed and replay scripts |

Detailed compliance will be validated
during implementation.

## 23. Migration Strategy

The proposed migration from a hypothetical
monolithic EventHub application uses
the Strangler Fig Pattern.

Proposed extraction order:

1. Delegate authentication to BaaS.
2. Extract Event Service.
3. Extract Query Service.
4. Extract Payment Service.
5. Extract Booking Service.
6. Extract ticket document generation into FaaS.

The API Gateway progressively routes
requests to the extracted services.

Data migration and service ownership
must be validated at each extraction step.

A detailed migration plan will be documented
during the final documentation phase.

## 24. Testing Strategy

The architecture will be validated using:

- Domain unit tests.
- Application use case tests.
- PostgreSQL integration tests.
- RabbitMQ integration tests.
- API integration tests.
- Concurrent reservation tests.
- Concurrent ticket check-in tests.
- Saga failure and compensation tests.
- Event replay tests.
- End-to-end booking tests.
- Observability and SLO measurements.

## 25. Local Deployment

Docker Compose will provide reproducible
local execution of the application.

The local environment includes:

- Frontend.
- API Gateway.
- Four business microservices.
- PostgreSQL.
- RabbitMQ.
- Simulated payment provider.
- FaaS runtime and event trigger.
- OpenTelemetry Collector.
- Jaeger.
- Prometheus.
- Grafana.

External BaaS configuration will be supplied
through environment variables.

The final application should start using:

docker compose up --build

Cloud infrastructure provisioning,
Kubernetes and Infrastructure as Code
are outside the project scope.

## 26. Architectural Trade-offs

| Decision | Benefit | Trade-off |
|----------|---------|-----------|
| Microservices | Independent responsibilities | Distributed complexity |
| Four services | Reduced project complexity | Larger Booking Service |
| Event Sourcing | Auditability and replay | Event versioning complexity |
| CQRS | Optimized read operations | Eventual consistency |
| Saga | Distributed coordination | Compensation complexity |
| RabbitMQ | Decoupled communication | Duplicate delivery handling |
| Supabase | Reduced development effort | External dependency |
| FaaS | On-demand processing | Runtime and trigger configuration |
| Jaeger | Dedicated trace visualization | Separate trace interface |
| Hexagonal Architecture | Testable business logic | Additional interfaces and adapters |

## 27. Architecture Validation

The architecture is considered validated when:

- Each business service owns its data.
- REST and asynchronous messaging work correctly.
- Concurrent reservations do not cause overselling.
- Booking and payment Saga handles failures.
- Orders and tickets can be reconstructed by replay.
- CQRS projections can be rebuilt.
- The FaaS function generates ticket documents.
- Authorization rules are enforced.
- Distributed traces reach the FaaS function.
- SLOs are measured and documented.
- The system starts reproducibly.

## 28. Conclusion

The proposed architecture combines microservices,
Hexagonal Architecture, event-driven communication,
Event Sourcing, CQRS and Saga orchestration.

BaaS and FaaS capabilities reduce non-core
implementation effort.

Resilience, security, automated testing and
observability support the reliability and
maintainability of the application.

The architecture will be refined according
to implementation and validation results.
