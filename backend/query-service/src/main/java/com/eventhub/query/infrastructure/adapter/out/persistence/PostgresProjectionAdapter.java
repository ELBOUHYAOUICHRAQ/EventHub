package com.eventhub.query.infrastructure.adapter.out.persistence;

import com.eventhub.query.application.port.out.ProjectionPort;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.UUID;
import java.time.Instant;
import java.sql.Timestamp;
import java.math.BigDecimal;

@Repository
public class PostgresProjectionAdapter
        implements ProjectionPort {

    private final JdbcTemplate jdbc;

    public PostgresProjectionAdapter(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public void updateOrder(
        UUID orderId,
        UUID eventId,
        UUID attendeeId,
        BigDecimal amount,
        String currency,
        String status,
        Instant occurredAt
    ) {

        jdbc.update("""
            INSERT INTO order_read_model (
                id, event_id, attendee_id,
                total_amount, currency, status, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT (id) DO UPDATE SET
                event_id = COALESCE(
                    EXCLUDED.event_id,
                    order_read_model.event_id
                ),
                attendee_id = COALESCE(
                    EXCLUDED.attendee_id,
                    order_read_model.attendee_id
                ),
                total_amount = COALESCE(
                    EXCLUDED.total_amount,
                    order_read_model.total_amount
                ),
                currency = COALESCE(
                    EXCLUDED.currency,
                    order_read_model.currency
                ),
                status = EXCLUDED.status,
                updated_at = EXCLUDED.updated_at
            WHERE EXCLUDED.updated_at >=
                  order_read_model.updated_at
            """,
            orderId, eventId, attendeeId,
            amount, currency, status,
            Timestamp.from(occurredAt)
        );
    }

    @Override
    public void updatePayment(
        UUID paymentId,
        UUID orderId,
        BigDecimal amount,
        String currency,
        String status,
        String providerReference,
        String reason,
        Instant occurredAt
    ) {

        jdbc.update("""
            INSERT INTO payment_read_model (
                id, order_id, amount, currency,
                status, provider_reference,
                failure_reason, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT (id) DO UPDATE SET
                amount = COALESCE(
                    EXCLUDED.amount,
                    payment_read_model.amount
                ),
                currency = COALESCE(
                    EXCLUDED.currency,
                    payment_read_model.currency
                ),
                status = EXCLUDED.status,
                provider_reference = COALESCE(
                    EXCLUDED.provider_reference,
                    payment_read_model.provider_reference
                ),
                failure_reason = EXCLUDED.failure_reason,
                updated_at = EXCLUDED.updated_at
            WHERE EXCLUDED.updated_at >=
                  payment_read_model.updated_at
            """,
            paymentId, orderId, amount, currency,
            status, providerReference, reason,
            Timestamp.from(occurredAt)
        );
    }

    @Override
    public void updateReservation(
        UUID reservationId,
        UUID orderId,
        UUID ticketTypeId,
        Integer quantity,
        String status,
        Instant expiresAt,
        Instant occurredAt
    ) {

        jdbc.update("""
            INSERT INTO reservation_read_model (
                id, order_id, ticket_type_id,
                quantity, status, expires_at, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT (id) DO UPDATE SET
                ticket_type_id = COALESCE(
                    EXCLUDED.ticket_type_id,
                    reservation_read_model.ticket_type_id
                ),
                quantity = COALESCE(
                    EXCLUDED.quantity,
                    reservation_read_model.quantity
                ),
                status = EXCLUDED.status,
                expires_at = COALESCE(
                    EXCLUDED.expires_at,
                    reservation_read_model.expires_at
                ),
                updated_at = EXCLUDED.updated_at
            WHERE EXCLUDED.updated_at >=
                  reservation_read_model.updated_at
            """,
            reservationId, orderId, ticketTypeId,
            quantity, status,
            expiresAt == null
                ? null : Timestamp.from(expiresAt),
            Timestamp.from(occurredAt)
        );
    }
}
