package com.eventhub.payment.security;

import java.util.UUID;

import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;

public final class OwnershipSecurity {

    private OwnershipSecurity() {}

    public static UUID currentUserId() {

        var auth = SecurityContextHolder
            .getContext()
            .getAuthentication();

        if (!(auth instanceof JwtAuthenticationToken jwt)
                || !auth.isAuthenticated()) {
            throw new AccessDeniedException(
                "Authentication required"
            );
        }

        try {
            return UUID.fromString(
                jwt.getToken().getSubject()
            );
        } catch (IllegalArgumentException | NullPointerException e) {
            throw new AccessDeniedException(
                "Invalid user identifier"
            );
        }
    }

    public static boolean isAdmin() {

        var auth = SecurityContextHolder
            .getContext()
            .getAuthentication();

        return auth != null &&
            auth.isAuthenticated() &&
            auth.getAuthorities().stream()
                .anyMatch(a ->
                    a.getAuthority().equals("ROLE_ADMIN")
                );
    }

    public static void requireOwner(UUID ownerId) {

        if (!currentUserId().equals(ownerId)) {
            throw new AccessDeniedException(
                "You do not own this resource"
            );
        }
    }

    public static void requireOwnerOrAdmin(UUID ownerId) {

        if (!isAdmin()) {
            requireOwner(ownerId);
        }
    }
}