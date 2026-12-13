package com.eventhub.query;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
import java.util.Map;

@RestController
public class TestController {

    @GetMapping("/api/dashboard/test")
    public Map<String, String> test() {
        return Map.of(
            "service", "query-service",
            "status", "OK"
        );
    }
}
