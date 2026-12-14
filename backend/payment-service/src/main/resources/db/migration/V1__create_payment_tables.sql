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
