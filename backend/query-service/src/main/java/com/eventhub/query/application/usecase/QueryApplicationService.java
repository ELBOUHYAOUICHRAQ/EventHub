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
