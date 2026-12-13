package com.eventhub.event.infrastructure.adapter.in.web;

import com.eventhub.event.domain.exception.*;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.Instant;
import java.util.Map;

@RestControllerAdvice
public class GlobalExceptionHandler {

    @ExceptionHandler(ResourceNotFoundException.class)
    public ResponseEntity<Map<String, Object>> notFound(
        ResourceNotFoundException exception
    ) {
        return error(
            HttpStatus.NOT_FOUND,
            exception.getMessage()
        );
    }

    @ExceptionHandler({
        InvalidStateException.class,
        InsufficientCapacityException.class
    })
    public ResponseEntity<Map<String, Object>> conflict(
        DomainException exception
    ) {
        return error(
            HttpStatus.CONFLICT,
            exception.getMessage()
        );
    }

    @ExceptionHandler(DomainException.class)
    public ResponseEntity<Map<String, Object>> badRequest(
        DomainException exception
    ) {
        return error(
            HttpStatus.BAD_REQUEST,
            exception.getMessage()
        );
    }

    @ExceptionHandler({
        IllegalArgumentException.class,
        ArithmeticException.class,
        NullPointerException.class
    })
    public ResponseEntity<Map<String, Object>> invalidInput(
        RuntimeException exception
    ) {
        return error(
            HttpStatus.BAD_REQUEST,
            "Invalid or missing input"
        );
    }

    private ResponseEntity<Map<String, Object>> error(
        HttpStatus status,
        String message
    ) {

        return ResponseEntity.status(status).body(
            Map.of(
                "timestamp", Instant.now().toString(),
                "status", status.value(),
                "error", status.getReasonPhrase(),
                "message", message
            )
        );
    }
}
