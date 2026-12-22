package com.eventhub.gateway.security;

import java.util.List;
import java.util.Map;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.web.reactive.EnableWebFluxSecurity;
import org.springframework.security.config.web.server.ServerHttpSecurity;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.oauth2.core.*;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.security.oauth2.jose.jws.SignatureAlgorithm;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.security.web.server.SecurityWebFilterChain;
import org.springframework.security.web.server.context.NoOpServerSecurityContextRepository;

import reactor.core.publisher.Mono;

@Configuration
@EnableWebFluxSecurity
public class GatewaySecurityConfig {

    @Bean
    SecurityWebFilterChain securityFilterChain(
            ServerHttpSecurity http) {

        return http
            .csrf(csrf -> csrf.disable())
            .securityContextRepository(
                NoOpServerSecurityContextRepository.getInstance()
            )
            .authorizeExchange(auth -> auth
                .pathMatchers("/actuator/health", "/actuator/prometheus").permitAll()
                .pathMatchers("/api/admin/**").hasRole("ADMIN")
                .pathMatchers("/api/dashboard/summary").hasRole("ADMIN")
                .pathMatchers("/api/payments/test/**").denyAll()
                .anyExchange().authenticated()
            )
            .oauth2ResourceServer(oauth -> oauth
                .jwt(jwt -> jwt.jwtAuthenticationConverter(token -> {

                    Map<String, Object> metadata =
                        token.getClaimAsMap("app_metadata");

                    Object role = metadata == null
                        ? null
                        : metadata.get("eventhub_role");

                    if (role instanceof String value &&
                        List.of("ATTENDEE", "ORGANIZER", "ADMIN")
                            .contains(value)) {

                        return Mono.just(
                            new JwtAuthenticationToken(
                                token,
                                List.of(new SimpleGrantedAuthority(
                                    "ROLE_" + value
                                ))
                            )
                        );
                    }

                    return Mono.just(
                        new JwtAuthenticationToken(token, List.of())
                    );
                }))
            )
            .build();
    }

    @Bean
    ReactiveJwtDecoder jwtDecoder(
        @Value("${SUPABASE_JWKS_URI}") String jwksUri,
        @Value("${SUPABASE_JWT_ISSUER}") String issuer) {

        NimbusReactiveJwtDecoder decoder =
            NimbusReactiveJwtDecoder
                .withJwkSetUri(jwksUri)
                .jwsAlgorithms(algorithms -> {
                    algorithms.add(SignatureAlgorithm.ES256);
                    algorithms.add(SignatureAlgorithm.RS256);
                })
                .build();

        OAuth2TokenValidator<Jwt> audience = jwt ->
            jwt.getAudience() != null &&
            jwt.getAudience().contains("authenticated")
                ? OAuth2TokenValidatorResult.success()
                : OAuth2TokenValidatorResult.failure(
                    new OAuth2Error(
                        "invalid_token",
                        "Invalid audience",
                        null
                    )
                );

        decoder.setJwtValidator(
            new DelegatingOAuth2TokenValidator<>(
                JwtValidators.createDefaultWithIssuer(issuer),
                audience
            )
        );

        return decoder;
    }
}