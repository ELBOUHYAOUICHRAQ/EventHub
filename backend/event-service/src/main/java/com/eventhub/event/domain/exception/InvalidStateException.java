package com.eventhub.event.domain.exception;

public class InvalidStateException
        extends DomainException {

    public InvalidStateException(String message) {
        super(message);
    }
}
