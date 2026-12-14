package com.eventhub.payment.infrastructure.adapter.in.web;

import com.eventhub.payment.application.port.in.*;
import com.eventhub.payment.domain.model.Payment;

import org.springframework.context.annotation.Profile;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@Profile("local-test")
@RequestMapping("/api/payments/test")
public class PaymentTestController {

    private final PaymentUseCase useCase;

    public PaymentTestController(PaymentUseCase useCase) {
        this.useCase = useCase;
    }

    @PostMapping("/process")
    public Payment process(
        @RequestBody ProcessPaymentCommand command
    ) {

        return useCase.process(command);
    }

    @PostMapping("/{id}/reconcile")
    public Payment reconcile(@PathVariable UUID id) {

        return useCase.reconcile(id);
    }
}
