
# EventHub - Event Service Flyway Migrations
# Author: Ichraq Elbouhyaoui

$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/event-service/src/main/resources/db/migration"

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

# ==========================================
# V1 - Business Tables
# ==========================================

New-Migration "V1__create_event_schema.sql" @'
CREATE TABLE events (
    id UUID PRIMARY KEY,
    organizer_id UUID NOT NULL,

    title VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    city VARCHAR(100) NOT NULL,
    venue VARCHAR(255) NOT NULL,
    category VARCHAR(100) NOT NULL,

    start_date TIMESTAMPTZ NOT NULL,
    end_date TIMESTAMPTZ NOT NULL,

    status VARCHAR(30) NOT NULL
        CHECK (status IN (
            'DRAFT',
            'PENDING_APPROVAL',
            'APPROVED',
            'PUBLISHED',
            'SUSPENDED',
            'CANCELLED',
            'COMPLETED'
        )),

    version BIGINT NOT NULL DEFAULT 0
        CHECK (version >= 0),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (end_date > start_date)
);


CREATE TABLE ticket_types (
    id UUID PRIMARY KEY,

    event_id UUID NOT NULL
        REFERENCES events(id),

    name VARCHAR(150) NOT NULL,

    price NUMERIC(12,2) NOT NULL
        CHECK (price >= 0),

    capacity INTEGER NOT NULL
        CHECK (capacity > 0),

    available_quantity INTEGER NOT NULL
        CHECK (available_quantity >= 0),

    reserved_quantity INTEGER NOT NULL DEFAULT 0
        CHECK (reserved_quantity >= 0),

    sold_quantity INTEGER NOT NULL DEFAULT 0
        CHECK (sold_quantity >= 0),

    version BIGINT NOT NULL DEFAULT 0
        CHECK (version >= 0),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT inventory_invariant CHECK (
        capacity::BIGINT =
            available_quantity::BIGINT
            + reserved_quantity::BIGINT
            + sold_quantity::BIGINT
    )
);


CREATE TABLE reservations (
    id UUID PRIMARY KEY,

    order_id UUID NOT NULL,

    ticket_type_id UUID NOT NULL
        REFERENCES ticket_types(id),

    quantity INTEGER NOT NULL
        CHECK (quantity > 0),

    unit_price NUMERIC(12,2) NOT NULL
        CHECK (unit_price >= 0),

    currency VARCHAR(3) NOT NULL DEFAULT 'MAD'
        CHECK (currency = 'MAD'),

    status VARCHAR(30) NOT NULL
        CHECK (status IN (
            'HELD',
            'PAYMENT_PENDING',
            'CONFIRMED',
            'RELEASED',
            'EXPIRED'
        )),

    expires_at TIMESTAMPTZ NOT NULL,

    payment_started_at TIMESTAMPTZ,

    version BIGINT NOT NULL DEFAULT 0
        CHECK (version >= 0),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_order_reservation
        UNIQUE (order_id, ticket_type_id),

    CHECK (expires_at > created_at),

    CHECK (
        status NOT IN ('PAYMENT_PENDING', 'CONFIRMED')
        OR payment_started_at IS NOT NULL
    )
);


CREATE TABLE inventory_restorations (
    id UUID PRIMARY KEY,

    cancellation_id UUID NOT NULL,
    order_id UUID NOT NULL,

    ticket_type_id UUID NOT NULL
        REFERENCES ticket_types(id),

    quantity INTEGER NOT NULL
        CHECK (quantity > 0),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT unique_inventory_restoration
        UNIQUE (cancellation_id, ticket_type_id)
);
'@

# ==========================================
# V2 - Outbox and Idempotent Consumer
# ==========================================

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
        CHECK (message_kind IN (
            'COMMAND',
            'EVENT'
        )),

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
        (
            message_kind = 'COMMAND'
            AND exchange_name = 'eventhub.commands'
        )
        OR
        (
            message_kind = 'EVENT'
            AND exchange_name = 'eventhub.events'
        )
    )
);


CREATE TABLE processed_messages (
    message_id UUID NOT NULL,

    consumer_name VARCHAR(100) NOT NULL,

    processed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    PRIMARY KEY (
        message_id,
        consumer_name
    )
);
'@

# ==========================================
# V3 - Database Indexes
# ==========================================

New-Migration "V3__create_indexes.sql" @'
CREATE INDEX idx_events_status_start_date
    ON events(status, start_date);

CREATE INDEX idx_events_city_category
    ON events(city, category);

CREATE INDEX idx_events_organizer
    ON events(organizer_id);

CREATE INDEX idx_ticket_types_event
    ON ticket_types(event_id);

CREATE INDEX idx_reservations_status_expiration
    ON reservations(status, expires_at);

CREATE INDEX idx_reservations_ticket_type
    ON reservations(ticket_type_id);

CREATE INDEX idx_inventory_restorations_ticket_type
    ON inventory_restorations(ticket_type_id);

CREATE INDEX idx_outbox_status_retry
    ON outbox_events(status, next_retry_at);
'@

Write-Host ""
Write-Host "========================================"
Write-Host "Flyway migrations generated successfully" `
    -ForegroundColor Green
Write-Host "========================================"
