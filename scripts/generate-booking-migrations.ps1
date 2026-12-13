
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/booking-service/src/main/resources/db/migration"

New-Item -Path $base -ItemType Directory -Force | Out-Null

function New-Migration {
    param(
        [string]$Name,
        [string]$Content
    )

    $path = Join-Path $base $Name

    if (Test-Path $path) {
        Write-Host "Already exists: $Name" -ForegroundColor Yellow
        return
    }

    Set-Content -Path $path -Value $Content -Encoding ASCII

    Write-Host "Created: $Name" -ForegroundColor Green
}

# V1 - Event Store

New-Migration "V1__create_event_store.sql" @'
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
'@

# V2 - Reliable Messaging

New-Migration "V2__create_messaging_tables.sql" @'
CREATE TABLE outbox_events (
    id UUID PRIMARY KEY,

    aggregate_id UUID NOT NULL,

    exchange_name VARCHAR(100) NOT NULL
        CHECK (exchange_name IN (
            'eventhub.commands',
            'eventhub.events'
        )),

    message_type VARCHAR(100) NOT NULL,

    message_kind VARCHAR(20) NOT NULL
        CHECK (message_kind IN ('COMMAND', 'EVENT')),

    routing_key VARCHAR(150) NOT NULL,

    payload JSONB NOT NULL,

    headers JSONB,

    status VARCHAR(30) NOT NULL DEFAULT 'PENDING'
        CHECK (status IN (
            'PENDING',
            'PUBLISHED',
            'FAILED'
        )),

    retry_count INTEGER NOT NULL DEFAULT 0
        CHECK (retry_count >= 0),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    published_at TIMESTAMPTZ,

    next_retry_at TIMESTAMPTZ,

    CHECK (
        (message_kind = 'COMMAND'
            AND exchange_name = 'eventhub.commands')
        OR
        (message_kind = 'EVENT'
            AND exchange_name = 'eventhub.events')
    )
);

CREATE TABLE processed_messages (
    message_id UUID NOT NULL,

    consumer_name VARCHAR(100) NOT NULL,

    processed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    PRIMARY KEY (message_id, consumer_name)
);

CREATE INDEX idx_booking_outbox_retry
    ON outbox_events(status, next_retry_at);
'@

Write-Host ""
Write-Host "Booking migrations generated successfully" `
    -ForegroundColor Green
