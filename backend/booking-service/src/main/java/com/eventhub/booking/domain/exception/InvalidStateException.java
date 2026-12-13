package com.eventhub.booking.domain.exception;

public class InvalidStateException extends DomainException {

    public InvalidStateException(String message) {
        super(message);
    }
}
