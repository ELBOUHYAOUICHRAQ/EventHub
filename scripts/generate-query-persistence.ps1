
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$base = Join-Path $root `
    "backend/query-service/src/main/java/com/eventhub/query"

function Write-Java {
    param(
        [string]$Path,
        [string]$Content
    )

    $fullPath = Join-Path $base $Path

    New-Item -ItemType Directory `
        -Path (Split-Path $fullPath) `
        -Force | Out-Null

    if (Test-Path $fullPath) {
        Write-Host "Already exists: $Path"
        return
    }

    Set-Content -Path $fullPath `
        -Value $Content -Encoding ASCII

    Write-Host "Created: $Path" -ForegroundColor Green
}

# ==========================================
# 1. Dashboard Read Model
# ==========================================

Write-Java "domain/model/DashboardSummary.java" @'
package com.eventhub.query.domain.model;

import java.math.BigDecimal;

public record DashboardSummary(
    long totalEvents,
    long publishedEvents,
    long totalOrders,
    long confirmedOrders,
    long failedOrders,
    long unknownPayments,
    BigDecimal totalRevenue
) {}
'@

# ==========================================
# 2. Event Read Model
# ==========================================

Write-Java "domain/model/EventReadModel.java" @'
package com.eventhub.query.domain.model;

import java.util.UUID;
import java.time.Instant;

public record EventReadModel(
    UUID id,
    UUID organizerId,
    String title,
    String description,
    String city,
    String venue,
    String category,
    String status,
    Instant startDate,
    Instant endDate
) {}
'@

# ==========================================
# 3. Order Read Model
# ==========================================

Write-Java "domain/model/OrderReadModel.java" @'
package com.eventhub.query.domain.model;

import java.util.UUID;
import java.math.BigDecimal;
import java.time.Instant;

public record OrderReadModel(
    UUID id,
    UUID attendeeId,
    UUID eventId,
    BigDecimal totalAmount,
    String currency,
    String status,
    UUID paymentId,
    Instant createdAt
) {}
'@

# ==========================================
# 4. Payment Read Model
# ==========================================

Write-Java "domain/model/PaymentReadModel.java" @'
package com.eventhub.query.domain.model;

import java.util.UUID;
import java.math.BigDecimal;

public record PaymentReadModel(
    UUID id,
    UUID orderId,
    BigDecimal amount,
    String currency,
    String status,
    String providerReference,
    String failureReason
) {}
'@

# ==========================================
# 5. Query Repository Port
# ==========================================

Write-Java "application/port/out/QueryRepositoryPort.java" @'
package com.eventhub.query.application.port.out;

import com.eventhub.query.domain.model.*;

import java.util.List;
import java.util.UUID;

public interface QueryRepositoryPort {

    DashboardSummary dashboard();

    List<EventReadModel> publishedEvents();

    List<OrderReadModel> ordersByAttendee(UUID attendeeId);

    List<PaymentReadModel> paymentsByOrder(UUID orderId);
}
'@

# ==========================================
# 6. Consumer Idempotency Port
# ==========================================

Write-Java "application/port/out/ProcessedMessagePort.java" @'
package com.eventhub.query.application.port.out;

import java.util.UUID;

public interface ProcessedMessagePort {

    boolean register(UUID messageId);
}
'@

# ==========================================
# 7. PostgreSQL Idempotency Adapter
# ==========================================

Write-Java "infrastructure/adapter/out/persistence/ProcessedMessageAdapter.java" @'
package com.eventhub.query.infrastructure.adapter.out.persistence;

import com.eventhub.query.application.port.out.ProcessedMessagePort;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.UUID;

@Repository
public class ProcessedMessageAdapter
        implements ProcessedMessagePort {

    private final JdbcTemplate jdbc;

    public ProcessedMessageAdapter(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public boolean register(UUID messageId) {

        int inserted = jdbc.update("""
            INSERT INTO query_processed_messages(message_id)
            VALUES (?)
            ON CONFLICT (message_id) DO NOTHING
            """, messageId);

        return inserted == 1;
    }
}
'@

# ==========================================
# 8. PostgreSQL Query Repository
# ==========================================

Write-Java "infrastructure/adapter/out/persistence/PostgresQueryAdapter.java" @'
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
'@

# ==========================================
# 9. Query Use Case
# ==========================================

Write-Java "application/port/in/QueryUseCase.java" @'
package com.eventhub.query.application.port.in;

import com.eventhub.query.domain.model.*;

import java.util.List;
import java.util.UUID;

public interface QueryUseCase {

    DashboardSummary dashboard();

    List<EventReadModel> publishedEvents();

    List<OrderReadModel> ordersByAttendee(UUID attendeeId);

    List<PaymentReadModel> paymentsByOrder(UUID orderId);
}
'@

# ==========================================
# 10. Query Application Service
# ==========================================

Write-Java "application/usecase/QueryApplicationService.java" @'
package com.eventhub.query.application.usecase;

import com.eventhub.query.application.port.in.QueryUseCase;
import com.eventhub.query.application.port.out.QueryRepositoryPort;
import com.eventhub.query.domain.model.*;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@Transactional(readOnly = true)
public class QueryApplicationService
        implements QueryUseCase {

    private final QueryRepositoryPort repository;

    public QueryApplicationService(
        QueryRepositoryPort repository
    ) {
        this.repository = repository;
    }

    @Override
    public DashboardSummary dashboard() {
        return repository.dashboard();
    }

    @Override
    public List<EventReadModel> publishedEvents() {
        return repository.publishedEvents();
    }

    @Override
    public List<OrderReadModel> ordersByAttendee(
        UUID attendeeId
    ) {
        return repository.ordersByAttendee(attendeeId);
    }

    @Override
    public List<PaymentReadModel> paymentsByOrder(
        UUID orderId
    ) {
        return repository.paymentsByOrder(orderId);
    }
}
'@

Write-Host ""
Write-Host "========================================"
Write-Host "QUERY PERSISTENCE GENERATED SUCCESSFULLY" `
    -ForegroundColor Green
Write-Host "========================================"
