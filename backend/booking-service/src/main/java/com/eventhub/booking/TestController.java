package com.eventhub.booking;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
import java.util.Map;

@RestController
public class TestController {

    @GetMapping("/api/orders/test")
    public Map<String, String> test() {
        return Map.of(
            "service", "booking-service",
            "status", "OK"
        );
    }
}
