package com.eventhub.event.application.port.in;

import com.eventhub.event.domain.model.Reservation;
import java.util.UUID;

public interface ReservationUseCase {

    Reservation reserve(ReserveSeatsCommand command);

    Reservation startPayment(UUID id);

    Reservation confirm(UUID id);

    Reservation release(UUID id, boolean safeCompensation);

    Reservation expire(UUID id);

    Reservation get(UUID id);
}
