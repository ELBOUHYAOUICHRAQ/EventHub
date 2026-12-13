package com.eventhub.booking.domain.exception;

public class ConcurrencyException extends DomainException {

    public ConcurrencyException(String message) {
        super(message);
    }
}
