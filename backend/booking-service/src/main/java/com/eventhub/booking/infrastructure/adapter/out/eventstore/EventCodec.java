package com.eventhub.booking.infrastructure.adapter.out.eventstore;

import com.eventhub.booking.domain.event.DomainEvent;
import com.eventhub.booking.domain.event.OrderEvents.*;
import com.eventhub.booking.domain.event.TicketEvents.*;

import org.springframework.stereotype.Component;

import tools.jackson.databind.json.JsonMapper;

@Component
public class EventCodec {

    private final JsonMapper mapper =
        JsonMapper.builder().build();

    public String serialize(DomainEvent event) {

        return mapper.writeValueAsString(event);
    }

    public DomainEvent deserialize(
        String eventType,
        String payload
    ) {

        Class<? extends DomainEvent> type =
            switch (eventType) {

                case "OrderCreated" ->
                    OrderCreated.class;

                case "SeatsReserved" ->
                    SeatsReserved.class;

                case "OrderPaymentStarted" ->
                    OrderPaymentStarted.class;

                case "PaymentOutcomeUnknown" ->
                    PaymentOutcomeUnknown.class;

                case "PaymentSucceeded" ->
                    PaymentSucceeded.class;

                case "OrderConfirmed" ->
                    OrderConfirmed.class;

                case "OrderFailed" ->
                    OrderFailed.class;

                case "OrderExpired" ->
                    OrderExpired.class;

                case "CancellationRequested" ->
                    CancellationRequested.class;

                case "OrderCancelled" ->
                    OrderCancelled.class;

                case "RefundRequested" ->
                    RefundRequested.class;

                case "OrderRefunded" ->
                    OrderRefunded.class;

                case "TicketIssued" ->
                    TicketIssued.class;

                case "TicketCheckedIn" ->
                    TicketCheckedIn.class;

                case "TicketCancelled" ->
                    TicketCancelled.class;

                case "TicketDocumentGenerated" ->
                    TicketDocumentGenerated.class;

                case "TicketDocumentFailed" ->
                    TicketDocumentFailed.class;

                default -> throw new IllegalArgumentException(
                    "Unknown event type: " + eventType
                );
            };

        return mapper.readValue(payload, type);
    }
}
