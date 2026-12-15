
package com.eventhub.event.application.usecase;

import com.eventhub.event.application.port.out.EventRepositoryPort;
import com.eventhub.event.application.port.out.TicketTypeRepositoryPort;

import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

@Component
@ConditionalOnProperty(
    name = "catalog.backfill.enabled",
    havingValue = "true"
)
public class CatalogBackfill implements ApplicationRunner {

    private static final Logger log =
        LoggerFactory.getLogger(CatalogBackfill.class);

    private final EventRepositoryPort events;
    private final TicketTypeRepositoryPort tickets;
    private final CatalogEventProducer catalog;

    public CatalogBackfill(
        EventRepositoryPort events,
        TicketTypeRepositoryPort tickets,
        CatalogEventProducer catalog
    ) {
        this.events = events;
        this.tickets = tickets;
        this.catalog = catalog;
    }

    @Override
    @Transactional
    public void run(ApplicationArguments args) {

        var eventList = events.findAll();
        var ticketList = tickets.findAll();

        eventList.forEach(catalog::publishEvent);
        ticketList.forEach(catalog::publishTicket);

        log.info(
            "Catalog backfill completed: events={}, ticketTypes={}",
            eventList.size(),
            ticketList.size()
        );
    }
}
