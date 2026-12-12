
# EventHub — Cloud-Native Event Booking Platform

## 1. Project Overview

EventHub is a cloud-native application designed for event management,
ticket reservation, payment processing, and entrance control.

The platform allows organizers to create and publish events,
attendees to discover events and purchase tickets, and administrators
to moderate the platform.

This project is developed as part of the Cloud Application
Development course.

## 2. Problem Statement

Event booking platforms face several technical challenges:

- Concurrent access to limited ticket inventory.
- Distributed transactions between booking and payment services.
- External payment provider failures.
- Data consistency across microservices.
- Asynchronous ticket generation and notifications.
- Application scalability, security, and observability.

EventHub addresses these challenges using cloud-native
architectural principles and distributed system design patterns.

## 3. Project Objectives

- Design a distributed microservices architecture.
- Apply Hexagonal Architecture to business services.
- Prevent ticket overselling under concurrent requests.
- Ensure consistency between bookings, payments, and tickets.
- Implement Event Sourcing for orders and tickets.
- Implement CQRS and event replay.
- Coordinate distributed transactions using the Saga Pattern.
- Integrate Backend-as-a-Service (BaaS).
- Implement event-driven Function-as-a-Service (FaaS).
- Apply resilience and observability patterns.
- Follow the Twelve-Factor App principles.
- Validate the application through automated tests.

## 4. System Actors

| Actor | Responsibilities |
|-------|------------------|
| Attendee | Search events, reserve tickets, pay, download tickets, cancel orders |
| Organizer | Create events, manage tickets, monitor sales, validate tickets |
| Administrator | Moderate events and manage users |
| Payment Provider | Process simulated payments and refunds |
| Notification Provider | Send confirmations, reminders, and cancellation notifications |

## 5. Proposed Architecture

EventHub is based on four business microservices.

| Service | Responsibility |
|---------|----------------|
| Event Service | Event management, ticket types, inventory, reservations |
| Booking Service | Orders, Saga orchestration, tickets, check-in |
| Payment Service | Payment processing, refunds, external provider integration |
| Query Service | CQRS read models, sales statistics, organizer dashboard |
| API Gateway | Request routing and authentication |

Each business microservice owns its database.

The application uses both synchronous REST communication
and asynchronous messaging through RabbitMQ.

## 6. Technology Stack

| Component | Technology |
|-----------|------------|
| Backend | Java 17, Spring Boot |
| Frontend | Angular |
| API Gateway | Spring Cloud Gateway |
| Database | PostgreSQL |
| Message Broker | RabbitMQ |
| Authentication BaaS | Supabase Auth |
| Storage BaaS | Supabase Storage |
| Profile Database BaaS | Supabase Database |
| FaaS | Event-driven ticket generator |
| Resilience | Resilience4j |
| Distributed Tracing | OpenTelemetry, Jaeger |
| Monitoring | Prometheus, Grafana |
| API Documentation | OpenAPI, Swagger |
| Testing | JUnit, Mockito, Testcontainers |
| Local Environment | Docker Compose |
| Version Control | Git, GitHub |

## 7. Architectural Patterns

The project plans to implement the following patterns:

- Microservices Architecture
- Database per Service
- API Gateway
- Hexagonal Architecture
- Event Sourcing
- CQRS
- Saga Orchestration
- Transactional Outbox
- Idempotent Consumer
- Circuit Breaker
- Retry with Exponential Backoff
- Timeout
- Strategy Pattern
- Adapter Pattern
- Repository Pattern
- Factory Pattern

## 8. Project Structure

```text
EventHub/
├── backend/
│   ├── api-gateway/
│   ├── event-service/
│   ├── booking-service/
│   ├── payment-service/
│   └── query-service/
├── frontend/
├── functions/
├── observability/
├── docs/
│   ├── diagrams/
│   ├── screenshots/
│   ├── adr/
│   ├── requirements.md
│   ├── business-rules.md
│   ├── architecture.md
│   ├── data-model.md
│   ├── event-catalog.md
│   └── slo.md
├── scripts/
├── tests/
├── .gitignore
└── README.md
```

## 9. Documentation

- [Requirements](docs/requirements.md)
- [Business Rules](docs/business-rules.md)
- [Architecture](docs/architecture.md)
- [Data Model](docs/data-model.md)
- [Event Catalog](docs/event-catalog.md)
- [Service Level Objectives](docs/slo.md)
- [Architecture Decision Records](docs/adr/)
- [Diagrams](docs/diagrams/)

## 10. Installation and Execution

Installation, configuration, execution, and testing instructions
will be added during the implementation phase.

The final application will support local execution using
Docker Compose.

## 11. Development Status

- [ ] Requirements analysis and architecture design
- [ ] Project initialization
- [ ] Event Service
- [ ] Authentication and BaaS integration
- [ ] Concurrent reservation management
- [ ] Booking Service and Event Sourcing
- [ ] RabbitMQ and Payment Service
- [ ] Saga orchestration
- [ ] Ticket generation and FaaS
- [ ] CQRS and Event Replay
- [ ] Resilience and Observability
- [ ] Angular Frontend
- [ ] Integration and Automated Testing
- [ ] Final Report
- [ ] Final Demonstration

## 12. Author

**Ichraq Elbouhyaoui**

Cloud Application Development — Academic Project