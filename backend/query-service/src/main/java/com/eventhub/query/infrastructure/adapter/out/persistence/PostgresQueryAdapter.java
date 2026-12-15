package com.eventhub.query.infrastructure.adapter.out.persistence;

import com.eventhub.query.application.port.out.QueryRepositoryPort;
import com.eventhub.query.domain.model.*;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.sql.Timestamp;
import java.time.Instant;
import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

@Repository
public class PostgresQueryAdapter
        implements QueryRepositoryPort {

    private final JdbcTemplate jdbc;

    public PostgresQueryAdapter(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public DashboardSummary dashboard() {

        return jdbc.queryForObject("""
            SELECT
                (SELECT COUNT(*) FROM event_read_model)
                    AS total_events,

                (SELECT COUNT(*) FROM event_read_model
                 WHERE status = 'PUBLISHED')
                    AS published_events,

                (SELECT COUNT(*) FROM order_read_model)
                    AS total_orders,

                (SELECT COUNT(*) FROM order_read_model
                 WHERE status = 'CONFIRMED')
                    AS confirmed_orders,

                (SELECT COUNT(*) FROM order_read_model
                 WHERE status = 'FAILED')
                    AS failed_orders,

                (SELECT COUNT(*) FROM payment_read_model
                 WHERE status = 'UNKNOWN')
                    AS unknown_payments,

                (SELECT COALESCE(SUM(amount), 0)
                 FROM payment_read_model
                 WHERE status = 'SUCCEEDED')
                    AS total_revenue
            """,

            (rs, rowNum) -> new DashboardSummary(
                rs.getLong("total_events"),
                rs.getLong("published_events"),
                rs.getLong("total_orders"),
                rs.getLong("confirmed_orders"),
                rs.getLong("failed_orders"),
                rs.getLong("unknown_payments"),
                rs.getBigDecimal("total_revenue")
            )
        );
    }

    @Override
    public List<EventReadModel> publishedEvents() {

        return jdbc.query("""
            SELECT *
            FROM event_read_model
            WHERE status = 'PUBLISHED'
            ORDER BY start_date
            """,

            (rs, rowNum) -> new EventReadModel(
                rs.getObject("id", UUID.class),
                rs.getObject("organizer_id", UUID.class),
                rs.getString("title"),
                rs.getString("description"),
                rs.getString("city"),
                rs.getString("venue"),
                rs.getString("category"),
                rs.getString("status"),
                toInstant(rs.getTimestamp("start_date")),
                toInstant(rs.getTimestamp("end_date"))
            )
        );
    }

    @Override
    public List<OrderReadModel> ordersByAttendee(
        UUID attendeeId
    ) {

        return jdbc.query("""
            SELECT *
            FROM order_read_model
            WHERE attendee_id = ?
            ORDER BY created_at DESC NULLS LAST
            """,

            (rs, rowNum) -> new OrderReadModel(
                rs.getObject("id", UUID.class),
                rs.getObject("attendee_id", UUID.class),
                rs.getObject("event_id", UUID.class),
                rs.getBigDecimal("total_amount"),
                rs.getString("currency"),
                rs.getString("status"),
                rs.getObject("payment_id", UUID.class),
                toInstant(rs.getTimestamp("created_at"))
            ),

            attendeeId
        );
    }

    @Override
    public List<PaymentReadModel> paymentsByOrder(
        UUID orderId
    ) {

        return jdbc.query("""
            SELECT *
            FROM payment_read_model
            WHERE order_id = ?
            """,

            (rs, rowNum) -> new PaymentReadModel(
                rs.getObject("id", UUID.class),
                rs.getObject("order_id", UUID.class),
                rs.getBigDecimal("amount"),
                rs.getString("currency"),
                rs.getString("status"),
                rs.getString("provider_reference"),
                rs.getString("failure_reason")
            ),

            orderId
        );
    }

    private Instant toInstant(Timestamp value) {

        return value == null
            ? null
            : value.toInstant();
    }
}
