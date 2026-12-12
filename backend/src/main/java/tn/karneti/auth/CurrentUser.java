package tn.karneti.auth;

import java.util.UUID;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import tn.karneti.common.ApiException;

/** Identity from the validated access token; business_id never comes from the request body. */
public record CurrentUser(UUID userId, UUID businessId) {

    public static CurrentUser get() {
        var auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth == null || !(auth.getPrincipal() instanceof Jwt jwt)) {
            throw new ApiException(401, "UNAUTHENTICATED", "Authentication required");
        }
        return new CurrentUser(UUID.fromString(jwt.getSubject()), UUID.fromString(jwt.getClaimAsString("bid")));
    }
}
