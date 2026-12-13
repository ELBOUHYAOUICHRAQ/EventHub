package com.eventhub.payment;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
import java.util.Map;

@RestController
public class TestController {

    @GetMapping("/api/payments/test")
    public Map<String, String> test() {
        return Map.of(
            "service", "payment-service",
            "status", "OK"
        );
    }
}
