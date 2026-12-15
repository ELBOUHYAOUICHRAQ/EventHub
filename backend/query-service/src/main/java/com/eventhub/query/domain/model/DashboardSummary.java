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
