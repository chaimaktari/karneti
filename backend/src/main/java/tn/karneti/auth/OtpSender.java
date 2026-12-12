package tn.karneti.auth;

/** Delivers a one-time reset code. Implementations must never log the code. */
public interface OtpSender {
    /** @return false when no channel is configured for this identifier (response stays neutral). */
    boolean send(String normalizedLogin, String code);
}
