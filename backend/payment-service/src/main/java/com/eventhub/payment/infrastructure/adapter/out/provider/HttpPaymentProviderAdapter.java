
package com.eventhub.payment.infrastructure.adapter.out.provider;

import com.eventhub.payment.application.port.out.PaymentProviderPort;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import tools.jackson.databind.json.JsonMapper;

import java.math.BigDecimal;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Map;

@Component
public class HttpPaymentProviderAdapter
        implements PaymentProviderPort {

    private static final Logger log =
        LoggerFactory.getLogger(HttpPaymentProviderAdapter.class);

    private final HttpClient client;
    private final JsonMapper mapper;
    private final String baseUrl;
    private final String scenario;

    public HttpPaymentProviderAdapter(
        @Value("${payment.provider.url:http://127.0.0.1:8090}")
        String baseUrl,

        @Value("${payment.provider.scenario:SUCCESS}")
        String scenario
    ) {

        this.baseUrl = baseUrl;
        this.scenario = scenario;

        this.mapper = JsonMapper.builder().build();

        this.client = HttpClient.newBuilder()
            .version(HttpClient.Version.HTTP_1_1)
            .connectTimeout(Duration.ofSeconds(3))
            .build();

        log.info(
            "Payment provider initialized: url={}, scenario={}",
            baseUrl, scenario
        );
    }

    @Override
    public Result charge(
        String idempotencyKey,
        BigDecimal amount,
        String currency
    ) {

        return post("/payments", Map.of(
            "idempotencyKey", idempotencyKey,
            "amount", amount,
            "currency", currency,
            "scenario", scenario
        ));
    }

    @Override
    public Result lookup(String idempotencyKey) {

        String key = URLEncoder.encode(
            idempotencyKey,
            StandardCharsets.UTF_8
        );

        try {

            HttpRequest request = HttpRequest.newBuilder()
                .uri(URI.create(baseUrl + "/payments/" + key))
                .timeout(Duration.ofSeconds(5))
                .header("Accept", "application/json")
                .GET()
                .build();

            return execute(request);

        } catch (Exception exception) {

            log.error("Payment lookup failed", exception);

            return unknownResult();
        }
    }

    @Override
    public Result refund(
        String idempotencyKey,
        String providerReference,
        BigDecimal amount
    ) {

        return post("/refunds", Map.of(
            "idempotencyKey", idempotencyKey,
            "providerReference", providerReference,
            "amount", amount
        ));
    }

    private Result post(
        String path,
        Map<String, Object> data
    ) {

        try {

            String json = mapper.writeValueAsString(data);

            HttpRequest request = HttpRequest.newBuilder()
                .uri(URI.create(baseUrl + path))
                .timeout(Duration.ofSeconds(5))
                .header("Content-Type", "application/json")
                .header("Accept", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(json))
                .build();

            return execute(request);

        } catch (Exception exception) {

            log.error("Payment provider POST failed", exception);

            return unknownResult();
        }
    }

    private Result execute(HttpRequest request) {

        try {

            HttpResponse<String> response = client.send(
                request,
                HttpResponse.BodyHandlers.ofString()
            );

            log.info(
                "Provider HTTP status: {}",
                response.statusCode()
            );

            if (response.statusCode() != 200) {

                log.warn(
                    "Provider rejected request: {}",
                    response.body()
                );

                return unknownResult();
            }

            Result result = mapper.readValue(
                response.body(),
                Result.class
            );

            if (result == null || result.outcome() == null) {
                return unknownResult();
            }

            if (result.outcome() == Outcome.SUCCEEDED &&
                (result.providerReference() == null ||
                 result.providerReference().isBlank())) {

                return unknownResult();
            }

            log.info("Provider outcome: {}", result.outcome());

            return result;

        } catch (InterruptedException exception) {

            Thread.currentThread().interrupt();

            log.error("Provider request interrupted", exception);

            return unknownResult();

        } catch (Exception exception) {

            log.error("Provider communication failed", exception);

            return unknownResult();
        }
    }

    private Result unknownResult() {

        return new Result(
            Outcome.UNKNOWN,
            null,
            "Provider response could not be confirmed"
        );
    }
}
