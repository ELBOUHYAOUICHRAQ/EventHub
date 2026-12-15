
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/query-service/src/main/resources/db/migration"

New-Item -ItemType Directory `
    -Path $base -Force | Out-Null

$path = Join-Path $base "V10__create_cqrs_read_models.sql"

if (Test-Path $path) {
    Write-Host "Migration already exists"
    exit
}

$sql = @'
CREATE TABLE IF NOT EXISTS event_read_model (
    id UUID PRIMARY KEY,
    organizer_id UUID,
    title VARCHAR(255),
    description TEXT,
    city VARCHAR(100),
    venue VARCHAR(255),
    category VARCHAR(100),
    status VARCHAR(50),
    start_date TIMESTAMPTZ,
    end_date TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS ticket_type_read_model (
    id UUID PRIMARY KEY,
    event_id UUID,
    name VARCHAR(100),
    price NUMERIC(19,2),
    capacity INTEGER,
    available_quantity INTEGER,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS order_read_model (
    id UUID PRIMARY KEY,
    attendee_id UUID,
    event_id UUID,
    total_amount NUMERIC(19,2),
    currency VARCHAR(3),
    status VARCHAR(50),
    payment_id UUID,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS payment_read_model (
    id UUID PRIMARY KEY,
    order_id UUID NOT NULL UNIQUE,
    amount NUMERIC(19,2),
    currency VARCHAR(3),
    status VARCHAR(50),
    provider_reference VARCHAR(255),
    failure_reason TEXT,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS reservation_read_model (
    id UUID PRIMARY KEY,
    order_id UUID,
    ticket_type_id UUID,
    quantity INTEGER,
    status VARCHAR(50),
    expires_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS ticket_read_model (
    id UUID PRIMARY KEY,
    order_id UUID,
    event_id UUID,
    attendee_id UUID,
    ticket_type_id UUID,
    status VARCHAR(50),
    document_url TEXT,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS query_processed_messages (
    message_id UUID PRIMARY KEY,
    processed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_query_event_status
    ON event_read_model(status);

CREATE INDEX IF NOT EXISTS idx_query_event_organizer
    ON event_read_model(organizer_id);

CREATE INDEX IF NOT EXISTS idx_query_ticket_type_event
    ON ticket_type_read_model(event_id);

CREATE INDEX IF NOT EXISTS idx_query_order_attendee
    ON order_read_model(attendee_id);

CREATE INDEX IF NOT EXISTS idx_query_order_event
    ON order_read_model(event_id);

CREATE INDEX IF NOT EXISTS idx_query_order_status
    ON order_read_model(status);

CREATE INDEX IF NOT EXISTS idx_query_payment_status
    ON payment_read_model(status);

CREATE INDEX IF NOT EXISTS idx_query_reservation_order
    ON reservation_read_model(order_id);

CREATE INDEX IF NOT EXISTS idx_query_ticket_order
    ON ticket_read_model(order_id);
'@

$encoding = New-Object System.Text.UTF8Encoding($false)

[System.IO.File]::WriteAllText(
    $path,
    $sql,
    $encoding
)

Write-Host ""
Write-Host "========================================"
Write-Host "CQRS migration generated successfully" `
    -ForegroundColor Green
Write-Host "========================================"
