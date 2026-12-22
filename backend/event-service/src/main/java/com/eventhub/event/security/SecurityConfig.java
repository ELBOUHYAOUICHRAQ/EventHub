package com.eventhub.event.security;

import java.util.List;
import java.util.Map;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.oauth2.core.*;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.security.oauth2.jose.jws.SignatureAlgorithm;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.http.HttpMethod;

@Configuration
@EnableWebSecurity
public class SecurityConfig {

    @Bean
    SecurityFilterChain securityFilterChain(HttpSecurity http)
            throws Exception {

        return http
            .csrf(AbstractHttpConfigurer::disable)
            .sessionManagement(session -> session
                .sessionCreationPolicy(
                    SessionCreationPolicy.STATELESS
                )
            )
            .authorizeHttpRequests(auth -> auth
                .requestMatchers("/actuator/health", "/actuator/prometheus").permitAll()

                .requestMatchers("/api/admin/**").hasRole("ADMIN")
.requestMatchers("/api/events/reservations/**").denyAll()
.requestMatchers(HttpMethod.GET, "/api/events/test")
    .hasAnyRole("ATTENDEE", "ORGANIZER", "ADMIN")
.requestMatchers(HttpMethod.GET, "/api/events/**").hasAnyRole("ATTENDEE", "ORGANIZER", "ADMIN")
.requestMatchers(HttpMethod.POST, "/api/events")
    .hasRole("ORGANIZER")
.requestMatchers(HttpMethod.POST, "/api/events/**")
    .denyAll()
.requestMatchers(HttpMethod.PUT, "/api/events/**")
    .denyAll()

                .anyRequest().denyAll()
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

                        return new JwtAuthenticationToken(
                            token,
                            List.of(new SimpleGrantedAuthority(
                                "ROLE_" + value
                            ))
                        );
                    }

                    return new JwtAuthenticationToken(
                        token,
                        List.of()
                    );
                }))
            )
            .build();
    }

    @Bean
    JwtDecoder jwtDecoder(
        @Value("${SUPABASE_JWKS_URI}") String jwksUri,
        @Value("${SUPABASE_JWT_ISSUER}") String issuer) {

        NimbusJwtDecoder decoder = NimbusJwtDecoder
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