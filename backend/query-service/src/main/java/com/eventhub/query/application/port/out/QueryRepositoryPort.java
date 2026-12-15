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
