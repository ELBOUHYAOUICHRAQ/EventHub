package com.eventhub.payment.infrastructure.adapter.in.web;

import com.eventhub.payment.domain.exception.PaymentException;

import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestControllerAdvice
public class GlobalExceptionHandler {

    @ExceptionHandler(PaymentException.class)
    public ResponseEntity<Map<String, Object>> handle(
        PaymentException exception
    ) {

        return ResponseEntity.badRequest().body(
            Map.of(
                "status", 400,
                "message", exception.getMessage()
            )
        );
    }
}
