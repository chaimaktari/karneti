package tn.karneti.auth;

import java.time.Duration;
import java.util.List;
import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties("karneti.auth")
public record AuthProperties(
        String jwtSecret,
        String issuer,
        String audience,
        Duration accessTtl,
        Duration refreshTtl,
        Duration otpTtl,
        int otpMaxAttempts,
        String otpPepper,
        List<String> corsOrigins,
        boolean cookieSecure,
        boolean phoneLoginEnabled) {

    public AuthProperties {
        if (jwtSecret == null || jwtSecret.length() < 32) {
            throw new IllegalStateException("karneti.auth.jwt-secret (KARNETI_JWT_SECRET) must be set, >= 32 chars");
        }
        if (otpPepper == null || otpPepper.length() < 16) {
            throw new IllegalStateException("karneti.auth.otp-pepper (KARNETI_OTP_PEPPER) must be set, >= 16 chars");
        }
    }
}
