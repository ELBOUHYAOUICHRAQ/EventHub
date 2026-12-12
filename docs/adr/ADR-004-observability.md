
# ADR-004 — Observability Architecture

**Author:** Ichraq Elbouhyaoui
**Status:** Accepted
**Version:** 1.0

## 1. Context

EventHub is a distributed application involving
multiple microservices, asynchronous messaging,
external providers and serverless processing.

Diagnosing failures requires visibility into
application metrics, logs and distributed traces.

The system must support measurable SLOs
for reservation and payment workflows.

## 2. Alternatives

### Option A — Jaeger-based Observability

- OpenTelemetry.
- OpenTelemetry Collector.
- Jaeger.
- Prometheus.
- Grafana.
- Structured JSON logs.

### Option B — PLT Stack

- Prometheus.
- Grafana Loki.
- Grafana Tempo.
- Grafana.
- OpenTelemetry instrumentation.

The PLT stack provides centralized observability
with metrics, logs and traces in Grafana.

## 3. Decision

EventHub adopts the Jaeger-based
observability architecture.

Selected technologies:

- Spring Boot Actuator for health endpoints.
- Micrometer for metrics instrumentation.
- Prometheus for metrics collection.
- Grafana for metrics and SLO visualization.
- OpenTelemetry for distributed tracing.
- OpenTelemetry Collector for trace collection.
- Jaeger for trace storage and visualization.
- Structured JSON logs written to stdout.

Grafana Tempo and Loki are not included
in the initial implementation.

## 4. Justification

Jaeger provides dedicated distributed trace
visualization and supports OpenTelemetry.

Its simplified local deployment is appropriate
for development, testing and demonstration.

Prometheus and Grafana provide the required
metrics collection and SLO visualization.

Structured logs support application diagnostics
without requiring an additional centralized
logging component.

This architecture balances observability
capabilities and implementation complexity
within the project's 15-day schedule.

## 5. Consequences

Positive consequences:

- Distributed request visibility.
- Identification of slow operations.
- Improved failure diagnosis.
- Measurable service quality.
- Reduced initial configuration complexity.

Negative consequences:

- Logs are not centrally indexed.
- Separate interfaces may be used for
  metrics and traces.
- Trace propagation requires configuration.
- Additional runtime resource consumption.

## 6. Mitigation

- Include trace IDs and correlation IDs in logs.
- Propagate trace context through HTTP.
- Propagate trace context through RabbitMQ.
- Preserve trace context in the outbox.
- Propagate context to the FaaS function.
- Use simplified local observability deployments.

## 7. Validation

- Visualize a complete booking workflow in Jaeger.
- Identify a simulated payment provider failure.
- Measure reservation success rate.
- Measure payment success rate.
- Measure P95 latency.
- Display SLO results in Grafana.
- Correlate structured logs with trace identifiers.

## 8. Future Evolution

Centralized logging with Loki or migration
to Grafana Tempo may be considered later.

These technologies are not required
for the initial EventHub implementation.

## 9. Related Documents

- docs/slo.md
- docs/architecture.md
- docs/event-catalog.md
