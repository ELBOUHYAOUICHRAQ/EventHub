
# ADR-008 — BaaS and FaaS Integration

**Author:** Ichraq Elbouhyaoui
**Status:** Proposed
**Version:** 1.0

## 1. Context

EventHub requires supporting capabilities
such as authentication, user profiles,
file storage and ticket document generation.

Implementing all these capabilities
as independent business services would
increase development and maintenance effort.

## 2. Alternatives

- Implement all supporting capabilities internally.
- Use managed Backend-as-a-Service capabilities.
- Implement ticket generation as a permanent service.
- Implement ticket generation as an event-triggered function.

## 3. Proposed Decision

EventHub uses Supabase for the following
BaaS capabilities:

### Supabase Auth

- User registration.
- User authentication.
- JWT issuance.
- Identity management.

### Supabase Database

- User profiles.
- User preferences.
- Non-core user information.

### Supabase Storage

- Event images.
- Private ticket PDF documents.

Ticket document generation is implemented
as an event-triggered FaaS function.

The exact FaaS runtime remains to be selected.

## 4. FaaS Workflow

1. Booking Service issues a ticket.
2. TicketIssued is published to RabbitMQ.
3. The FaaS trigger invokes the function.
4. The function generates a QR code.
5. The function generates a PDF document.
6. The document is uploaded to Supabase Storage.
7. TicketDocumentGenerated is published.
8. Booking Service records the document reference.

The function is stateless and idempotent.

Ticket validity remains the responsibility
of Booking Service.

## 5. Justification

BaaS reduces implementation effort
for supporting capabilities.

The development effort can focus on
reservations, payments, Event Sourcing,
Saga orchestration and CQRS.

FaaS is appropriate for short-lived,
event-triggered document generation.

It avoids introducing a permanent
business microservice solely for PDF generation.

## 6. Consequences

Positive consequences:

- Reduced development effort.
- Reuse of managed backend capabilities.
- Clear separation of supporting concerns.
- Event-triggered document processing.

Negative consequences:

- External platform dependency.
- Potential network failures.
- Security policy configuration.
- FaaS runtime and trigger complexity.
- Possible cold start latency.

## 7. Mitigation

- Use ports and adapters for external integrations.
- Store credentials in environment variables.
- Apply Supabase Row Level Security policies.
- Use private storage buckets.
- Use stable ticket document paths.
- Implement idempotent function execution.
- Preserve distributed tracing context.
- Support document generation retries.

## 8. Open Questions

- Confirm that the three Supabase capabilities
  satisfy the required BaaS scope.
- Select a compatible FaaS runtime.
- Validate RabbitMQ event-trigger integration.
- Validate OpenTelemetry propagation to FaaS.

## 9. Validation

- Users can register and authenticate.
- Unauthorized profile access is rejected.
- Ticket documents are stored privately.
- TicketIssued triggers function execution.
- Duplicate executions do not duplicate
  business tickets.
- Generated documents can be downloaded securely.
- The FaaS execution is visible in Jaeger.

## 10. Related Documents

- docs/architecture.md
- docs/data-model.md
- docs/event-catalog.md
- docs/requirements.md
