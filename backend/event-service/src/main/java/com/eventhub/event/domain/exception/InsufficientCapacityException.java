package com.eventhub.event.domain.exception;

public class InsufficientCapacityException
        extends DomainException {

    public InsufficientCapacityException(String message) {
        super(message);
    }
}
