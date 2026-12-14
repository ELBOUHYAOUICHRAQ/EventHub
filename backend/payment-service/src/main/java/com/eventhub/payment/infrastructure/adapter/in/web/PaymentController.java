package com.eventhub.payment.infrastructure.adapter.in.web;

import com.eventhub.payment.application.port.in.PaymentUseCase;
import com.eventhub.payment.domain.model.Payment;

import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@RequestMapping("/api/payments")
public class PaymentController {

    private final PaymentUseCase useCase;

    public PaymentController(PaymentUseCase useCase) {
        this.useCase = useCase;
    }

    @GetMapping("/{id}")
    public Payment get(@PathVariable UUID id) {
        return useCase.get(id);
    }

    @GetMapping("/order/{orderId}")
    public Payment getByOrder(
        @PathVariable UUID orderId
    ) {
        return useCase.getByOrderId(orderId);
    }
}
