
# EventHub — Requirements Specification

**Author:** Ichraq Elbouhyaoui
**Project:** Cloud Application Development
**Version:** 1.0
**Status:** Initial design

---

## 1. Introduction

This document defines the functional and non-functional
requirements of EventHub, a cloud-native event booking platform.

The objective is to establish clear system requirements
and measurable acceptance criteria before implementation.

## 2. System Actors

| Actor | Description |
|-------|-------------|
| Attendee | Searches events, reserves tickets, makes payments, downloads tickets and cancels orders. |
| Organizer | Creates and manages events, configures ticket types, monitors sales and validates tickets. |
| Administrator | Moderates events and manages users. |
| Payment Provider | External simulated system responsible for payments and refunds. |
| Notification Provider | External system responsible for email and SMS notifications, which may be simulated. |

## 3. Functional Requirements

| ID | Requirement | Description | Responsible Component |
|----|-------------|-------------|-----------------------|
| FR01 | Accounts and Access | Register, log in, manage profiles and roles. | Supabase Auth and Database |
| FR02 | Event Management | Create, edit, publish and cancel events with venue, date, category, prices and capacity. | Event Service |
| FR03 | Event Search | Search events by keyword, date, category and city. | Event Service |
| FR04 | Reservation | Temporarily reserve tickets for 10 minutes and prevent overselling. | Event and Booking Services |
| FR05 | Payment | Process simulated payments and handle success, failure and timeout. | Payment Service |
| FR06 | Ticket Issuance | Issue unique and verifiable tickets after successful payment and allow PDF download. | Booking Service and FaaS |
| FR07 | Cancellation and Refund | Cancel orders according to a refund policy and refund paid orders when an event is cancelled. | Booking and Payment Services |
| FR08 | Notifications | Send confirmation, reminder and cancellation notifications. | Notification Adapter |
| FR09 | Organizer Dashboard | Display sales, remaining capacity and revenue using CQRS read models. | Query Service |
| FR10 | Moderation | Approve, suspend or remove events and block users. | Event Service and BaaS |
| FR11 | Check-in | Validate ticket codes and prevent multiple uses of the same ticket. | Booking Service |

## 4. Non-Functional Requirements

The following targets are proposed for the local
development and validation environment.

| ID | Quality Attribute | Measurable Requirement | Validation Method |
|----|-------------------|------------------------|-------------------|
| NFR01 | Consistency | Zero ticket overselling under concurrent requests. | Concurrency test |
| NFR02 | Consistency | Zero duplicate payment charges. | Idempotency test |
| NFR03 | Consistency | Zero valid tickets issued without confirmed payment. | Integration test |
| NFR04 | Consistency | Every successful payment eventually results in ticket issuance or a compensating refund. | Saga failure test |
| NFR05 | Consistency | A ticket can be successfully checked in only once. | Concurrent check-in test |
| NFR06 | Performance | Reservation P95 latency must be below or equal to 500 ms under the defined nominal workload. | Load test |
| NFR07 | Performance | Nominal payment P95 latency must be below or equal to 3 seconds. | Performance test |
| NFR08 | Reliability | Technical success rate of eligible nominal bookings must be at least 99%. | Prometheus metrics |
| NFR09 | Reliability | Technical success rate of eligible nominal payments must be at least 99%. | Prometheus metrics |
| NFR10 | Resilience | Event search remains available during payment provider failure. | Failure scenario test |
| NFR11 | Security | All protected operations reject unauthorized requests. | Authentication and authorization tests |
| NFR12 | Observability | A complete booking trace is visible from the API Gateway to the FaaS function. | Jaeger trace |
| NFR13 | Scalability | Two Event Service instances can process concurrent reservations without overselling. | Multi-instance concurrency test |
| NFR14 | Maintainability | Domain logic can be tested without Spring, a database or network access. | Unit tests |
| NFR15 | Evolvability | A new payment provider or notification channel can be integrated without modifying the domain core. | Adapter implementation test |
| NFR16 | Portability | The configured application can be started locally using one Docker Compose command. | Deployment validation |
| NFR17 | Security | No private credentials or secrets are committed to Git. | Repository inspection |

## 5. User Stories

### US01 — Account Management

As an attendee, I want to register and log in
so that I can access the platform.

Related requirement: FR01.

Acceptance criteria:

- A user can create an account with valid information.
- A registered user can log in.
- Invalid credentials are rejected.
- A user can view and update their profile.
- Users cannot assign themselves privileged roles.
- Blocked users cannot perform protected operations.

### US02 — Event Management

As an organizer, I want to create and manage events
so that attendees can purchase tickets.

Related requirement: FR02.

Acceptance criteria:

- An organizer can create an event.
- An event contains a title, description, date, venue and category.
- An organizer can define ticket types, prices and capacity.
- An organizer can modify their own events.
- An approved event can be published.
- An organizer cannot modify another organizer's events.

### US03 — Event Search

As an attendee, I want to search and filter events
so that I can find events that interest me.

Related requirement: FR03.

Acceptance criteria:

- Published events are displayed.
- Events can be filtered by keyword, category, city and date.
- Event details and ticket availability are displayed.
- Suspended and cancelled events are not available for booking.

### US04 — Ticket Reservation

As an attendee, I want to reserve tickets temporarily
so that I have enough time to complete my payment.

Related requirement: FR04.

Acceptance criteria:

- The requested quantity must be strictly positive.
- A reservation succeeds when sufficient capacity is available.
- Available capacity decreases after a successful reservation.
- A reservation is rejected when capacity is insufficient.
- An unpaid reservation expires after 10 minutes if payment
  processing has not started.
- Expired reservations release their held capacity.
- Concurrent reservations never cause overselling.

### US05 — Payment

As an attendee, I want to pay for my reservation
so that my order can be confirmed.

Related requirement: FR05.

Acceptance criteria:

- The payment amount is calculated by the backend.
- A successful payment is recorded.
- A rejected payment triggers reservation compensation.
- A payment timeout triggers payment status reconciliation.
- Retried payment requests do not cause duplicate charges.
- A confirmed payment and valid reservation allow ticket issuance.

### US06 — Ticket Issuance

As an attendee, I want to receive and download
my electronic tickets after successful payment.

Related requirement: FR06.

Acceptance criteria:

- Tickets are issued only after payment confirmation.
- Each ticket has a unique verification code.
- A QR code and PDF document are generated.
- The PDF is stored securely.
- Only authorized users can download their tickets.
- Duplicate events do not generate duplicate tickets.

### US07 — Cancellation and Refund

As an attendee, I want to cancel my order
and receive a refund according to the refund policy.

Related requirement: FR07.

Acceptance criteria:

- An attendee can cancel their eligible orders.
- The refund amount follows the configured policy.
- Refunded or cancelled tickets are invalidated.
- Capacity is restored when applicable.
- Cancelling an event triggers refunds for its paid orders.
- Duplicate cancellation requests do not cause duplicate refunds.

### US08 — Notifications

As an attendee, I want to receive notifications
so that I stay informed about my reservations.

Related requirement: FR08.

Acceptance criteria:

- A confirmation notification is generated after purchase.
- A reminder is generated before the event.
- A cancellation notification is generated when applicable.
- Notification failures do not invalidate successful bookings.
- Notifications may be simulated.

### US09 — Organizer Dashboard

As an organizer, I want to consult event statistics
so that I can monitor ticket sales and revenue.

Related requirement: FR09.

Acceptance criteria:

- The dashboard displays the number of tickets sold.
- The dashboard displays remaining capacity.
- The dashboard displays revenue and refunds.
- Statistics are obtained from a CQRS read model.
- The read model is updated from domain events.
- The read model can be rebuilt through event replay.
- Organizers can only access their own event statistics.

### US10 — Platform Moderation

As an administrator, I want to moderate events and users
so that the platform remains secure and reliable.

Related requirement: FR10.

Acceptance criteria:

- An administrator can approve events.
- An administrator can suspend or remove events.
- An administrator can block users.
- Unauthorized users cannot access administration operations.
- Suspended events cannot receive new reservations.

### US11 — Ticket Check-in

As an organizer, I want to validate ticket codes
so that only authorized attendees can enter the event.

Related requirement: FR11.

Acceptance criteria:

- A valid ticket can be checked in.
- An invalid or cancelled ticket is rejected.
- A ticket belonging to another event is rejected.
- An organizer can validate tickets only for their own events.
- A previously used ticket is rejected.
- Concurrent check-in requests cannot validate the same ticket twice.

## 6. Requirements Prioritization

All eleven functional requirements are part of the
required project scope.

Implementation priorities define the development order
and do not remove mandatory requirements.

| Priority | Requirements | Implementation Focus |
|----------|--------------|----------------------|
| P1 | FR01, FR02, FR03, FR04 | Accounts, events and reservations |
| P2 | FR05, FR06, FR07 | Payment, tickets and refunds |
| P3 | FR08, FR09, FR10, FR11 | Notifications, dashboard, moderation and check-in |

## 7. Technical Requirements

| ID | Technical Requirement | Proposed Solution |
|----|-----------------------|-------------------|
| TR01 | Microservices Architecture | Four independent business services |
| TR02 | Database per Service | Four isolated PostgreSQL databases |
| TR03 | Synchronous Communication | REST APIs |
| TR04 | Asynchronous Communication | RabbitMQ |
| TR05 | API Gateway | Spring Cloud Gateway |
| TR06 | Hexagonal Architecture | Domain, Application, Ports and Adapters |
| TR07 | Event Sourcing | Orders and Tickets |
| TR08 | Event Versioning | Aggregate version and schema version |
| TR09 | CQRS | Query Service and read models |
| TR10 | Event Replay | Aggregate and projection reconstruction |
| TR11 | Saga Pattern | Booking Service orchestration |
| TR12 | Reliable Messaging | Transactional Outbox and idempotent consumers |
| TR13 | Resilience | Timeout, Retry with Backoff and Circuit Breaker |
| TR14 | Backend-as-a-Service | Authentication, Storage and Profiles Database |
| TR15 | Function-as-a-Service | Event-driven ticket PDF and QR generation |
| TR16 | Observability | OpenTelemetry, Jaeger and structured logs |
| TR17 | Metrics and SLOs | Prometheus and Grafana |
| TR18 | Design Patterns | Strategy, Adapter, Factory and Repository |
| TR19 | Twelve-Factor App | External configuration and stateless processes |
| TR20 | Migration Patterns | Strangler Fig migration plan |
| TR21 | Automated Testing | JUnit, Mockito and Testcontainers |
| TR22 | API Documentation | OpenAPI and Swagger |
| TR23 | Local Execution | Docker Compose |

## 8. Project Constraints

- The project is developed individually.
- The focus is application architecture rather than cloud infrastructure.
- Payment and notification providers may be simulated.
- Kubernetes and Infrastructure as Code are outside the project scope.
- The application must support a reproducible local execution.
- Important architectural decisions must be justified.
- Source code, documentation, a PDF report and a working demonstration must be delivered.

## 9. Assumptions and Design Decisions

- Java 17 and Spring Boot are used for backend services.
- Angular is used for the frontend.
- PostgreSQL is used for transactional data and event storage.
- RabbitMQ is used for asynchronous messaging.
- Orders and tickets are grouped within Booking Service.
- Reservation duration is initially set to 10 minutes.
- MAD is the initial supported currency.
- The payment provider is simulated.
- Supabase provides the proposed BaaS capabilities.
- The exact FaaS runtime remains to be selected.
- Performance targets must be validated experimentally.

## 10. Definition of Done

A requirement is considered completed when:

- Its business logic is implemented.
- Its API or message contract is documented.
- Relevant security rules are applied.
- Automated tests validate its acceptance criteria.
- Error scenarios are handled.
- Relevant documentation is updated.
- The implementation is committed to Git.

## 11. Conclusion

This requirements specification establishes the functional
and technical foundations of EventHub.

It will guide the architecture design, implementation,
testing and final project validation.
