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
