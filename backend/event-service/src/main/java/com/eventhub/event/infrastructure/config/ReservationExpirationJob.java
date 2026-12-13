package com.eventhub.event.infrastructure.config;

import com.eventhub.event.application.port.in.ReservationUseCase;
import com.eventhub.event.application.port.out.ReservationRepositoryPort;
import com.eventhub.event.domain.model.Reservation;

import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.time.Instant;

@Component
public class ReservationExpirationJob {

    private static final Logger log =
        LoggerFactory.getLogger(
            ReservationExpirationJob.class
        );

    private final ReservationRepositoryPort repository;
    private final ReservationUseCase useCase;

    public ReservationExpirationJob(
            ReservationRepositoryPort repository,
            ReservationUseCase useCase) {

        this.repository = repository;
        this.useCase = useCase;
    }

    @Scheduled(fixedDelay = 30000)
    public void expireReservations() {

        Instant now = Instant.now();

        for (Reservation reservation : repository.findAll()) {

            if (reservation.canExpire(now)) {

                try {
                    useCase.expire(reservation.id());
                }
                catch (RuntimeException exception) {
                    log.error(
                        "Reservation expiration failed: {}",
                        reservation.id(),
                        exception
                    );
                }
            }
        }
    }
}
