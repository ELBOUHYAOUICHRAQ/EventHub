package com.eventhub.payment.application.port.in;

import com.eventhub.payment.domain.model.Payment;

import java.util.UUID;

public interface PaymentUseCase {

    Payment process(ProcessPaymentCommand command);

    Payment get(UUID paymentId);

    Payment getByOrderId(UUID orderId);

    Payment reconcile(UUID paymentId);
}
