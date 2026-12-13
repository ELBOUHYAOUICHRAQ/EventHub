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
