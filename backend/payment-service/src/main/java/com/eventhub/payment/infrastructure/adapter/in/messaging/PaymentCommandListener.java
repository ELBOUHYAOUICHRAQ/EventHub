package com.eventhub.payment.infrastructure.adapter.in.messaging;

import com.eventhub.payment.application.port.in.ProcessPaymentCommand;
import com.eventhub.payment.application.port.in.PaymentUseCase;
import com.eventhub.payment.application.port.out.MessageEnvelope;

import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.amqp.AmqpRejectAndDontRequeueException;
import org.springframework.stereotype.Component;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import tools.jackson.databind.json.JsonMapper;
import tools.jackson.core.type.TypeReference;

@Component
public class PaymentCommandListener {

    private static final Logger log =
        LoggerFactory.getLogger(PaymentCommandListener.class);

    private final PaymentUseCase payments;

    private final JsonMapper mapper =
        JsonMapper.builder().build();

    public PaymentCommandListener(PaymentUseCase payments) {
        this.payments = payments;
    }

    @RabbitListener(queues = "payment.queue")
    public void receive(Message raw) {

        String key = raw.getMessageProperties()
            .getReceivedRoutingKey();

        if (!"payment.process".equals(key)) {
            throw new AmqpRejectAndDontRequeueException(
                "Unsupported command: " + key
            );
        }

        var message = mapper.readValue(
            raw.getBody(),
            new TypeReference<
                MessageEnvelope<ProcessPaymentCommand>
            >() {}
        );

        if (message == null ||
            message.schemaVersion() != 1 ||
            message.payload() == null ||
            message.messageId() == null ||
            !"ProcessPayment".equals(message.messageType())) {

            throw new AmqpRejectAndDontRequeueException(
                "Invalid payment command"
            );
        }

        var command = message.payload();

        log.info("Processing payment for order {}",
            command.orderId());

        var payment = payments.process(command);

        log.info("Payment completed: order={}, status={}",
            payment.orderId(), payment.status());
    }
}
