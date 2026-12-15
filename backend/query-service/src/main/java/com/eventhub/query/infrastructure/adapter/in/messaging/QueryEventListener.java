package com.eventhub.query.infrastructure.adapter.in.messaging;

import com.eventhub.query.application.usecase.ProjectionService;

import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import tools.jackson.databind.json.JsonMapper;

@Component
public class QueryEventListener {

    private static final Logger log =
        LoggerFactory.getLogger(QueryEventListener.class);

    private final ProjectionService projections;

    private final JsonMapper mapper =
        JsonMapper.builder().build();

    public QueryEventListener(
        ProjectionService projections
    ) {
        this.projections = projections;
    }

    @RabbitListener(
        queues = "query.queue",
        autoStartup = "${query.consumer.enabled:false}"
    )
    public void receive(Message raw) {

        String key = raw.getMessageProperties()
            .getReceivedRoutingKey();

        var message = mapper.readTree(raw.getBody());

        projections.project(key, message);

        log.info(
            "Projection processed: routingKey={}",
            key
        );
    }
}
