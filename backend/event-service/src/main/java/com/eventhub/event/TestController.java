
package com.eventhub.event;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
import java.util.Map;

@RestController
public class TestController {

    @GetMapping("/api/events/test")
    public Map<String, String> test() {
        return Map.of(
            "service", "event-service",
            "status", "OK"
        );
    }
}
