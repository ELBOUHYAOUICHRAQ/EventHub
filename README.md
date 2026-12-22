# EventHub — Cloud-Native Event Booking Platform

## 1. Project Overview

EventHub is a cloud-native event management and ticket booking
platform based on a distributed microservices architecture.

The platform allows attendees to discover events, reserve tickets,
perform simulated payments and download PDF tickets with QR codes.

## 2. Architecture

The application follows a microservices architecture with
hexagonal architecture principles.

| Component | Technology | Port |
|-----------|------------|------|
| Frontend | Angular | 4200 |
| API Gateway | Spring Cloud Gateway | 8080 |
| Event Service | Spring Boot | 8081 |
| Booking Service | Spring Boot | 8082 |
| Payment Service | Spring Boot | 8083 |
| Query Service | Spring Boot | 8084 |
| Mock Payment Provider | Python | 8090 |
| PostgreSQL | Docker | 5432 |
| RabbitMQ | Docker | 5672 |
| RabbitMQ Management | Docker | 15672 |
| Prometheus | Docker | 9090 |
| Grafana | Docker | 3000 |
| Jaeger | Docker | 16686 |

```mermaid
graph TD
    U["Attendee"] --> A["Angular Frontend"]
    A --> G["API Gateway"]
    A --> AUTH["Supabase Auth"]

    G --> E["Event Service"]
    G --> B["Booking Service"]
    G --> P["Payment Service"]
    G --> Q["Query Service"]

    E --> ED[("Event DB")]
    B --> BD[("Booking DB")]
    P --> PD[("Payment DB")]
    Q --> QD[("Query DB")]

    E --> R["RabbitMQ"]
    R --> E
    B --> R
    R --> B
    P --> R
    R --> P
    R --> Q

    P --> MP["Mock Payment Provider"]

    R --> T["Python Ticket Consumer"]
    T --> F["Supabase Edge Function"]
    F --> S["Supabase Storage"]
    S --> A
```

## 4. Architectural Patterns

- Microservices Architecture
- Hexagonal Architecture
- Database per Service
- API Gateway
- Event-Driven Architecture
- Saga Orchestration
- Transactional Outbox
- CQRS
- Event Sourcing concepts
- Idempotent Message Processing
- Backend as a Service
- Function as a Service

## 5. Technology Stack

### Backend
- Java
- Spring Boot
- Spring Cloud Gateway
- Spring Security
- Spring Data JPA
- Maven
- PostgreSQL
- RabbitMQ

### Frontend
- Angular
- TypeScript
- HTML and CSS
- Supabase JavaScript SDK

### Cloud Services
- Supabase Authentication
- Supabase Storage
- Supabase Edge Functions
- Python RabbitMQ Consumer

### Observability
- Spring Boot Actuator
- Micrometer
- Prometheus
- Grafana
- OpenTelemetry
- Jaeger

### Quality and DevOps
- Docker Compose
- Git and GitHub
- JUnit
- JaCoCo
- GitHub Actions

## 6. Security

Authentication is implemented using Supabase Auth and JWT tokens.

The application defines three roles:

- ATTENDEE
- ORGANIZER
- ADMIN

Spring Security protects backend endpoints and implements
role-based access control.

Ticket files are stored in a private Supabase Storage bucket.
Storage policies are intended to restrict access to ticket owners.

Environment secrets must never be committed to Git.

## 7. Booking and Payment Workflow

1. The attendee authenticates.
2. The attendee selects a published event.
3. The Booking Service creates an order.
4. The Saga orchestrator coordinates the payment workflow.
5. The Payment Service communicates with the mock payment provider.
6. The reservation is confirmed after successful payment.
7. An order.confirmed event is published through RabbitMQ.
8. The ticket generator invokes the Supabase Edge Function.
9. A PDF ticket containing a QR code is generated.
10. The attendee downloads the ticket.

## 8. Running the Project

### Prerequisites

- Java 21
- Node.js and npm
- Python 3
- Docker Desktop
- Git
- A configured Supabase project

### Infrastructure

Start PostgreSQL and RabbitMQ:

    docker compose up -d

Start the monitoring infrastructure:

    docker compose -p eventhub-monitoring -f docker-compose.monitoring.yml up -d

### Environment

Create a local .env file using the project configuration.

Required Supabase variables include:

    SUPABASE_URL
    SUPABASE_PUBLISHABLE_KEY
    SUPABASE_JWT_ISSUER
    SUPABASE_JWKS_URI
    TICKET_GENERATOR_SECRET

Configure the database, RabbitMQ and payment provider settings
according to the backend application configuration.

### Backend

Load the environment variables in each PowerShell session:

    . .\scripts\load-env.ps1

Enable the observability profile:

    $env:SPRING_PROFILES_INCLUDE = "observability"

For the Query Service:

    $env:QUERY_CONSUMER_ENABLED = "true"

Start each microservice from its directory:

    .\mvnw.cmd spring-boot:run

Start the mock payment provider before testing payments.

### Ticket Generator

From serverless/ticket-generator:

    py -3.10 -m venv .venv
    .\.venv\Scripts\python.exe -m pip install -r requirements.txt
    .\.venv\Scripts\python.exe consumer.py

The generate-ticket Edge Function must be deployed to Supabase
and configured with the corresponding server-side secret.

### Frontend

From the frontend directory:

    npm ci
    npx ng serve --port=4200 --proxy-config=proxy.conf.json

Application URL:

    http://localhost:4200

## 9. Monitoring

- Prometheus: http://localhost:9090
- Grafana: http://localhost:3000
- Jaeger: http://localhost:16686
- RabbitMQ: http://localhost:15672

The Grafana dashboard JSON is available under:

    monitoring/grafana/dashboards/

## 10. Testing

Run the Maven tests from each backend service:

    .\mvnw.cmd test

Run the local availability smoke test:

    powershell.exe -File scripts/smoke-test.ps1

JaCoCo reports, when generated, are available under:

    target/site/jacoco/index.html

## 11. Continuous Integration

The GitHub Actions workflow builds the five backend services
and the Angular frontend.

The initial workflow focuses on compilation and packaging.
Full integration testing in CI requires external service configuration.

## 12. Current Limitations

- Payments use a simulated external provider.
- Automated tests primarily validate Spring application startup.
- Advanced business and failure scenario tests remain necessary.
- Organizer functionality and authorization require further validation.
- Payment reconciliation requires further testing.
- QR code entrance validation is not fully implemented.
- Monitoring endpoints are configured for local demonstration.
- Production deployment and security hardening remain future work.

## 13. Academic Project

Cloud Application Development — INPT

Author: Ichraq Elbouhyaoui
