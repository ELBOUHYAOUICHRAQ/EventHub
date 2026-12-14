
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/payment-service/src/main/resources/db/migration"

New-Item -Path $base -ItemType Directory -Force | Out-Null

function New-Migration {
    param(
        [string]$Name,
        [string]$Content
    )

    $path = Join-Path $base $Name

    if (Test-Path $path) {
        Write-Host "Already exists: $Name"
        return
    }

    Set-Content -Path $path -Value $Content -Encoding ASCII

    Write-Host "Created: $Name" -ForegroundColor Green
}

# V1 - Payments and refunds

New-Migration "V1__create_payment_tables.sql" @'
CREATE TABLE payments (
    id UUID PRIMARY KEY,

    order_id UUID NOT NULL UNIQUE,

    amount NUMERIC(19,2) NOT NULL
        CHECK (amount > 0),

    currency VARCHAR(3) NOT NULL
        CHECK (currency = 'MAD'),

    idempotency_key VARCHAR(255) NOT NULL UNIQUE,

    status VARCHAR(30) NOT NULL
        CHECK (status IN (
            'PENDING',
            'PROCESSING',
            'SUCCEEDED',
            'FAILED',
            'UNKNOWN',
            'REFUNDED'
        )),

    provider_reference VARCHAR(255) UNIQUE,

    failure_reason TEXT,

    version BIGINT NOT NULL DEFAULT 0,

    created_at TIMESTAMPTZ NOT NULL,

    updated_at TIMESTAMPTZ NOT NULL
);

CREATE TABLE refunds (
    id UUID PRIMARY KEY,

    payment_id UUID NOT NULL UNIQUE
        REFERENCES payments(id),

    order_id UUID NOT NULL,

    amount NUMERIC(19,2) NOT NULL
        CHECK (amount > 0),

    idempotency_key VARCHAR(255) NOT NULL UNIQUE,

    status VARCHAR(30) NOT NULL
        CHECK (status IN (
            'PENDING',
            'PROCESSING',
            'SUCCEEDED',
            'FAILED',
            'UNKNOWN'
        )),

    provider_reference VARCHAR(255) UNIQUE,

    reason TEXT,

    version BIGINT NOT NULL DEFAULT 0,

    created_at TIMESTAMPTZ NOT NULL,

    updated_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX idx_payments_status
    ON payments(status);

CREATE INDEX idx_refunds_status
    ON refunds(status);
'@

# V2 - Reuse the existing messaging schema

$source = Join-Path $root `
    "backend/booking-service/src/main/resources/db/migration/V2__create_messaging_tables.sql"

if (-not (Test-Path $source)) {
    throw "Booking messaging migration not found"
}

$messagingSql = Get-Content $source -Raw

$messagingSql = $messagingSql.Replace(
    "idx_booking_outbox_retry",
    "idx_payment_outbox_retry"
)

New-Migration "V2__create_messaging_tables.sql" $messagingSql

Write-Host ""
Write-Host "Payment migrations generated successfully" `
    -ForegroundColor Green
