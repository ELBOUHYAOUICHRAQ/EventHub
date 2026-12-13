CREATE TABLE aggregate_versions (
    aggregate_id UUID PRIMARY KEY,

    aggregate_type VARCHAR(50) NOT NULL
        CHECK (aggregate_type IN ('ORDER', 'TICKET')),

    version BIGINT NOT NULL DEFAULT 0
        CHECK (version >= 0)
);

CREATE TABLE event_store (
    event_id UUID PRIMARY KEY,

    aggregate_id UUID NOT NULL
        REFERENCES aggregate_versions(aggregate_id),

    aggregate_type VARCHAR(50) NOT NULL
        CHECK (aggregate_type IN ('ORDER', 'TICKET')),

    version BIGINT NOT NULL
        CHECK (version > 0),

    event_type VARCHAR(100) NOT NULL,

    payload JSONB NOT NULL,

    schema_version INTEGER NOT NULL DEFAULT 1
        CHECK (schema_version > 0),

    correlation_id UUID,

    causation_id UUID,

    occurred_at TIMESTAMPTZ NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_aggregate_version
        UNIQUE (aggregate_id, version)
);

CREATE TABLE ticket_issuance (
    issuance_key VARCHAR(255) PRIMARY KEY,

    ticket_id UUID NOT NULL UNIQUE,

    order_id UUID NOT NULL,

    ticket_type_id UUID NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_event_store_type
    ON event_store(event_type);

CREATE INDEX idx_event_store_occurred_at
    ON event_store(occurred_at);

CREATE INDEX idx_ticket_issuance_order
    ON ticket_issuance(order_id);
