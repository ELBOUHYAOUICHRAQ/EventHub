package com.eventhub.booking.application.usecase;

import com.eventhub.booking.application.port.in.*;
import com.eventhub.booking.application.port.out.*;
import com.eventhub.booking.domain.model.*;
import com.eventhub.booking.domain.event.DomainEvent;
import com.eventhub.booking.domain.exception.*;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

@Service
@Transactional
public class BookingApplicationService
        implements BookingUseCase {

    private final OrderRepositoryPort orders;
    private final EventStorePort eventStore;
    private final ReservationCommandProducer reservationProducer;

    public BookingApplicationService(
        OrderRepositoryPort orders,
        EventStorePort eventStore,
        ReservationCommandProducer reservationProducer
    ) {
        this.orders = orders;
        this.eventStore = eventStore;
        this.reservationProducer = reservationProducer;
    }

    @Override
    public Order create(CreateOrderCommand command) {

        if (command == null ||
            command.attendeeId() == null ||
            command.eventId() == null ||
            command.items() == null ||
            command.items().isEmpty()) {

            throw new DomainException(
                "Invalid order request"
            );
        }

        for (var item : command.items()) {

            if (item == null ||
                item.ticketTypeId() == null ||
                item.quantity() <= 0) {

                throw new DomainException(
                    "Invalid order item"
                );
            }
        }

        List<OrderItem> items = command.items()
            .stream()
            .map(item -> new OrderItem(
                item.ticketTypeId(),
                null,
                item.quantity(),
                null
            ))
            .toList();

        Order order = Order.create(
            command.attendeeId(),
            command.eventId(),
            items,
            Instant.now()
        );

        if (order.getItems().size() != 1) {
            throw new DomainException(
                "Only one ticket type is supported for now"
            );
        }

        orders.save(order);
        reservationProducer.send(order);

        return order;
    }

    @Override
    @Transactional(readOnly = true)
    public Order get(UUID id) {

        return orders.findById(id)
            .orElseThrow(() ->
                new ResourceNotFoundException(
                    "Order not found: " + id
                )
            );
    }

    @Override
    @Transactional(readOnly = true)
    public List<DomainEvent> history(UUID id) {

        List<DomainEvent> history =
            eventStore.load(id, "ORDER");

        if (history.isEmpty()) {

            throw new ResourceNotFoundException(
                "Order history not found"
            );
        }

        return history;
    }
}

