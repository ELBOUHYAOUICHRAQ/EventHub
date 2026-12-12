
# EventHub — Service Level Indicators and Objectives

**Author:** Ichraq Elbouhyaoui
**Project:** Cloud Application Development
**Version:** 1.0
**Status:** Initial design

---

## 1. Introduction

EventHub is a distributed cloud-native application that
requires measurable reliability, performance, consistency
and availability objectives.

This document defines the Service Level Indicators (SLIs)
and Service Level Objectives (SLOs) used to evaluate
the quality of the application.

The proposed objectives will be validated experimentally
during the implementation and testing phases.

## 2. Definitions

### 2.1. Service Level Indicator (SLI)

An SLI is a quantitative measurement of a service's
actual performance or reliability.

Examples:

- Booking success rate.
- Payment success rate.
- Reservation latency.
- Payment processing latency.
- Service availability.

### 2.2. Service Level Objective (SLO)

An SLO is a target value that a service should achieve
for a specific SLI during a defined measurement window.

Example:

At least 99% of eligible booking requests should
complete successfully.

### 2.3. Service Level Agreement (SLA)

An SLA is a contractual agreement between a service
provider and its customers.

EventHub is an academic project and does not define
a commercial SLA.

### 2.4. Error Budget

An error budget represents the amount of failure
permitted by an SLO.

For a success rate objective of 99%:

Error Budget = 100% - 99% = 1%

For 1,000 eligible requests, the maximum permitted
number of technical failures is 10.

## 3. Critical User Journeys

The following user journeys are considered critical:

1. Ticket reservation.
2. Payment processing.
3. Ticket issuance.
4. Ticket check-in.
5. Event discovery.
6. Organizer dashboard access.

Booking and payment are the primary SLO measurement
targets because they involve limited resources,
distributed transactions and external dependencies.

## 4. Service Level Objectives

| ID | Service | SLI | SLO Target | Validation Method |
|----|---------|-----|------------|-------------------|
| SLO01 | Booking | Technical reservation success rate | >= 99% | Prometheus |
| SLO02 | Booking | Reservation P95 latency | <= 500 ms | Load test |
| SLO03 | Payment | Technical payment success rate | >= 99% | Prometheus |
| SLO04 | Payment | Nominal payment P95 latency | <= 3 seconds | Load test |
| SLO05 | Event | Event search availability during payment provider failure | >= 99% | Failure test |
| SLO06 | Booking and FaaS | Ticket document generation P95 latency | <= 10 seconds | Integration test |
| SLO07 | Query | Dashboard projection update P95 latency | <= 5 seconds | Event processing test |

All values are proposed targets and not measured results.

The nominal workload and test environment must be
documented before validation.

## 5. Consistency and Safety Invariants

Unlike statistical SLOs, the following invariants
must always be respected.

| ID | Invariant | Expected Result |
|----|-----------|-----------------|
| INV01 | Ticket overselling | Zero |
| INV02 | Duplicate payment charges | Zero |
| INV03 | Duplicate ticket check-in | Zero |
| INV04 | Valid tickets issued without confirmed payment | Zero |
| INV05 | Duplicate ticket issuance | Zero |
| INV06 | Duplicate refunds | Zero |
| INV07 | Successful payments without eventual ticket issuance or compensating refund | Zero unresolved cases after recovery |

These invariants will be validated through automated
concurrency, integration and failure recovery tests.

## 6. SLI Calculation

### 6.1. Reservation Success Rate

Reservation Success Rate =
(Successful Eligible Reservations /
Total Eligible Reservation Requests) * 100

Target: >= 99%

Expected business rejections, such as insufficient
capacity or invalid requests, are excluded from
the eligible request population.

Technical failures and unresolved timeouts are
included as failures.

### 6.2. Payment Success Rate

Payment Success Rate =
(Successful Eligible Payments /
Total Eligible Payment Requests) * 100

Target: >= 99%

Expected payment declines are excluded from
the eligible request population.

Provider unavailability, internal errors and
unresolved payment timeouts are technical failures.

Repeated requests using the same idempotency key
are counted as one logical payment operation.

### 6.3. Reservation Latency

Reservation latency is measured from the acceptance
of a valid booking request at the API Gateway until
the reservation reaches a confirmed or rejected state.

Target:

P95 Reservation Latency <= 500 ms

For asynchronous operations, the initial HTTP
response time is not sufficient to measure
the complete reservation duration.

### 6.4. Payment Latency

Payment latency is measured from the acceptance
of a payment request until the final payment
outcome is available.

Target:

P95 Nominal Payment Latency <= 3 seconds

Nominal latency is measured when the simulated
payment provider is operating normally.

Failure recovery latency is measured separately.

### 6.5. Event Search Availability

Event Search Availability =
(Successful Valid Search Requests /
Total Valid Search Requests) * 100

Target: >= 99%

The search service must remain available when
the payment provider is unavailable.

### 6.6. Ticket Generation Latency

Ticket generation latency is measured from
TicketIssued until the PDF document is successfully
stored and its availability is recorded.

Target:

P95 Ticket Generation Latency <= 10 seconds

### 6.7. Dashboard Projection Latency

Projection latency is measured from the creation
of a relevant domain event until the corresponding
read model update has been completed.

Target:

P95 Projection Latency <= 5 seconds

## 7. Measurement Window and Workload

The initial validation environment is local
and uses Docker Compose.

| Parameter | Proposed Value |
|-----------|----------------|
| Warm-up duration | 2 minutes |
| Measurement window | 10 minutes |
| Concurrent virtual users | 10 |
| Booking requests | At least 100 eligible operations |
| Payment requests | At least 100 eligible operations |
| Database | PostgreSQL |
| Message broker | RabbitMQ |
| Payment provider | Simulated HTTP provider |

The test dataset must contain sufficient ticket
capacity for nominal performance measurements.

Concurrency tests with intentionally limited
capacity are executed separately.

The final report must document the actual workload,
hardware configuration, sample size and results.

A short local test does not demonstrate
production-level availability.

## 8. Proposed Application Metrics

The following metrics will be exposed using
Micrometer and Spring Boot Actuator.

| Metric | Type | Description |
|--------|------|-------------|
| eventhub_booking_operations_total | Counter | Number of completed logical booking operations |
| eventhub_booking_duration_seconds | Histogram | End-to-end reservation duration |
| eventhub_payment_operations_total | Counter | Number of completed logical payment operations |
| eventhub_payment_duration_seconds | Histogram | End-to-end payment duration |
| eventhub_reservation_oversell_total | Counter | Detected overselling violations |
| eventhub_duplicate_charge_total | Counter | Detected duplicate payment charges |
| eventhub_ticket_generation_duration_seconds | Histogram | Ticket document generation duration |
| eventhub_ticket_checkin_total | Counter | Ticket validation attempts |
| eventhub_refund_operations_total | Counter | Refund operation outcomes |
| eventhub_projection_duration_seconds | Histogram | Event-to-projection update duration |
| eventhub_saga_compensation_total | Counter | Saga compensation outcomes |
| eventhub_outbox_pending | Gauge | Number of unpublished outbox messages |
| eventhub_payment_pending | Gauge | Number of unresolved payment operations |

The exact metric names will be verified after
Micrometer instrumentation is implemented.

Metrics will use bounded labels such as:

- outcome: success, technical_failure, business_rejection
- service: event, booking, payment, query

User identifiers, order identifiers and ticket
identifiers must not be used as metric labels.

## 9. Prometheus Queries

The following PromQL queries are proposed for
the planned metric names and labels.

### 9.1. Reservation Success Rate

```promql
100 *
sum(increase(eventhub_booking_operations_total{
  outcome="success"
}[10m]))
/
sum(increase(eventhub_booking_operations_total{
  outcome=~"success|technical_failure"
}[10m]))
```

### 9.2. Reservation P95 Latency

```promql
histogram_quantile(
  0.95,
  sum by (le) (
    rate(eventhub_booking_duration_seconds_bucket[10m])
  )
)
```

### 9.3. Payment Success Rate

```promql
100 *
sum(increase(eventhub_payment_operations_total{
  outcome="success"
}[10m]))
/
sum(increase(eventhub_payment_operations_total{
  outcome=~"success|technical_failure"
}[10m]))
```

### 9.4. Payment P95 Latency

```promql
histogram_quantile(
  0.95,
  sum by (le) (
    rate(eventhub_payment_duration_seconds_bucket[10m])
  )
)
```

Latency metrics are expressed in seconds.

Histogram buckets must be configured in Micrometer.

Nominal performance queries must be evaluated during
a controlled nominal test window.

If no eligible requests are observed, the success
rate is undefined rather than automatically 100%.

Unresolved operations must also be monitored and
accounted for when evaluating test results.

## 10. Observability Architecture

EventHub will use the following tools:

| Tool | Responsibility |
|------|----------------|
| Spring Boot Actuator | Health checks and metric endpoints |
| Micrometer | Application metrics instrumentation |
| Prometheus | Metrics collection and SLI calculation |
| Grafana | Dashboards and SLO visualization |
| OpenTelemetry | Distributed tracing instrumentation |
| Jaeger | Distributed trace visualization |

Each microservice will expose health and metrics
endpoints where appropriate.

Planned endpoints:

- /actuator/health
- /actuator/metrics
- /actuator/prometheus

Management endpoints must be protected and must
not expose sensitive information publicly.

## 11. Distributed Tracing

A complete booking journey must be traceable
through the following components:

1. API Gateway.
2. Booking Service.
3. Event Service.
4. RabbitMQ.
5. Payment Service.
6. Booking Service confirmation.
7. Ticket issuance.
8. Ticket Generator FaaS.

Trace context must be propagated through HTTP
headers, RabbitMQ message headers and the
function invocation.

Structured logs will include trace identifiers
and correlation identifiers where appropriate.

Sensitive information must not be recorded in logs.

## 12. Failure Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| Payment provider unavailable | Circuit breaker and controlled failure |
| Payment timeout | Reconciliation without duplicate charges |
| RabbitMQ temporarily unavailable | Pending outbox messages are retried |
| Notification provider unavailable | Successful booking remains valid |
| Duplicate message received | No duplicate business effects |
| Query Service unavailable | Booking can continue independently |
| FaaS execution fails | Ticket document generation can be retried |
| Concurrent reservations | No ticket overselling |

## 13. Validation Plan

### Test 1 — Nominal Reservation

Execute valid reservations with sufficient capacity.

Measure:

- Reservation success rate.
- Reservation P95 latency.
- Number of technical failures.

### Test 2 — Nominal Payment

Execute payments using the simulated provider
in SUCCESS mode.

Measure:

- Payment success rate.
- Payment P95 latency.
- Duplicate payment charges.

### Test 3 — Concurrent Reservation

Execute 100 concurrent requests for 10 tickets.

Expected result:

- 10 successful reservations.
- 90 business rejections.
- Zero overselling.

### Test 4 — Payment Provider Failure

Make the payment provider unavailable.

Verify:

- Timeout behavior.
- Retry with backoff.
- Circuit breaker activation.
- Continued event search availability.
- Reservation recovery or compensation.

### Test 5 — Distributed Tracing

Execute a complete successful booking.

Verify that the distributed trace covers
the gateway, services, broker and FaaS.

### Test 6 — Event Replay

Rebuild the order and ticket states and
the organizer dashboard read model.

Verify that reconstructed business states
and statistics match the original results.

## 14. SLO Validation Results

This table will be completed during testing.

| SLO | Target | Measured Result | Status |
|-----|--------|-----------------|--------|
| SLO01 | >= 99% | Not measured | Pending |
| SLO02 | <= 500 ms | Not measured | Pending |
| SLO03 | >= 99% | Not measured | Pending |
| SLO04 | <= 3 seconds | Not measured | Pending |
| SLO05 | >= 99% | Not measured | Pending |
| SLO06 | <= 10 seconds | Not measured | Pending |
| SLO07 | <= 5 seconds | Not measured | Pending |

## 15. Traceability

| Requirement | Related SLO or Invariant |
|-------------|--------------------------|
| NFR01 | INV01 |
| NFR02 | INV02 |
| NFR03 | INV04 |
| NFR04 | INV07 |
| NFR05 | INV03 |
| NFR06 | SLO02 |
| NFR07 | SLO04 |
| NFR08 | SLO01 |
| NFR09 | SLO03 |
| NFR10 | SLO05 |
| NFR12 | Distributed tracing validation |
| NFR13 | INV01 and multi-instance concurrency test |

## 16. Conclusion

The defined SLIs and SLOs provide measurable
quality objectives for EventHub.

They support the evaluation of performance,
reliability, resilience and distributed consistency.

Actual results will be collected using automated
tests, Prometheus metrics and distributed traces
during the validation phase.
