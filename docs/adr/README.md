
# EventHub — Architecture Decision Records

**Author:** Ichraq Elbouhyaoui

This directory contains the architectural decisions
made during the design and development of EventHub.

## Decision Index

| ID | Decision | Status |
|----|----------|--------|
| ADR-001 | [Microservices and Hexagonal Architecture](ADR-001-architecture.md) | Accepted |
| ADR-002 | [RabbitMQ Message Broker](ADR-002-message-broker.md) | Accepted |
| ADR-003 | [Hybrid Communication](ADR-003-communication.md) | Accepted |
| ADR-004 | [Observability Architecture](ADR-004-observability.md) | Accepted |
| ADR-005 | [Data Persistence](ADR-005-data-persistence.md) | Accepted |
| ADR-006 | [Distributed Consistency](ADR-006-distributed-consistency.md) | Accepted |
| ADR-007 | [Event Sourcing and CQRS](ADR-007-event-sourcing-cqrs.md) | Accepted |
| ADR-008 | [BaaS and FaaS Integration](ADR-008-baas-faas.md) | Proposed |

## ADR Status Definitions

- Proposed: A decision awaiting confirmation.
- Accepted: A selected architectural decision.
- Deprecated: A decision that is no longer recommended.
- Superseded: A decision replaced by another ADR.

## ADR Structure

Each ADR documents:

- Context.
- Alternatives.
- Decision.
- Justification.
- Consequences.
- Mitigation.
- Validation.

Architectural decisions may evolve during
implementation and testing.

Important changes must be documented
without losing the previous decision history.
