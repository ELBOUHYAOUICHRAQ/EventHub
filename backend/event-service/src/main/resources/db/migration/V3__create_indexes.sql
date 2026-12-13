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
