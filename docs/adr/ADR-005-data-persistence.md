
# ADR-005 — PostgreSQL and Database per Service

**Author:** Ichraq Elbouhyaoui
**Status:** Accepted
**Version:** 1.0

## 1. Context

EventHub manages transactional business data,
limited ticket inventory, financial operations,
domain events and reporting projections.

Data integrity and service autonomy
are essential architectural requirements.

## 2. Alternatives

- Shared relational database.
- Separate relational databases per service.
- NoSQL databases.
- Multiple independent database technologies.

## 3. Decision

EventHub uses PostgreSQL and follows
the Database per Service pattern.

Database ownership:

| Service | Database |
|---------|----------|
| Event Service | event_db |
| Booking Service | booking_db |
| Payment Service | payment_db |
| Query Service | query_db |

For local development, one PostgreSQL instance
hosts four isolated logical databases.

Each service uses separate database credentials.

Flyway manages version-controlled
database schema migrations.

## 4. Justification

PostgreSQL provides:

- ACID transactions.
- Relational integrity constraints.
- Atomic conditional updates.
- Concurrency control.
- Unique constraints.
- Decimal monetary data types.
- JSONB support for event payloads.
- Reliable indexing mechanisms.

Database per Service prevents direct
cross-service data access and reduces
database-level coupling.

A single local PostgreSQL instance
reduces operational resource requirements.

## 5. Persistence Strategies

Event Service uses state-based persistence.

Booking Service uses Event Sourcing
with local read projections.

Payment Service uses state-based persistence.

Query Service uses CQRS read models
and a durable projection event log.

## 6. Consequences

Positive consequences:

- Clear data ownership.
- Independent schema evolution.
- Strong local data integrity.
- Reproducible database migrations.

Negative consequences:

- No direct cross-service database joins.
- Distributed transaction complexity.
- Additional database configuration.
- Shared physical database failure risk
  in the local deployment.

## 7. Mitigation

- Use Saga for distributed transactions.
- Use REST and messaging for data exchange.
- Use CQRS for reporting.
- Use database constraints and transactions.
- Use Flyway for schema management.

## 8. Validation

- Each service accesses only its own database.
- Database migrations execute successfully.
- Concurrent reservations do not oversell.
- Duplicate identifiers are rejected.
- Event payloads can be stored and reconstructed.

## 9. Related Documents

- docs/data-model.md
- docs/architecture.md
- docs/business-rules.md
