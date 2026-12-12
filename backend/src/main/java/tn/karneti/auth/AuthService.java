package tn.karneti.auth;

import java.sql.Timestamp;
import java.time.Clock;
import java.time.Instant;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tn.karneti.common.ApiException;

@Service
public class AuthService {

    private static final Logger log = LoggerFactory.getLogger(AuthService.class);

    public record Tokens(String accessToken, long expiresIn, String refreshToken, Me me) {}

    public record Me(UUID userId, String displayName, String login, UUID businessId, boolean onboarded,
                     String trade, String language) {}

    private record UserRow(UUID id, String passwordHash, String status) {}

    private final JdbcClient db;
    private final PasswordEncoder encoder;
    private final TokenService tokens;
    private final AuthProperties props;
    private final OtpSender otp;
    private final Clock clock;
    private final String dummyHash;

    public AuthService(JdbcClient db, PasswordEncoder encoder, TokenService tokens, AuthProperties props,
                       OtpSender otp, Clock clock) {
        this.db = db;
        this.encoder = encoder;
        this.tokens = tokens;
        this.props = props;
        this.otp = otp;
        this.clock = clock;
        this.dummyHash = encoder.encode("timing-equalizer-not-a-password");
    }

    static void checkPassword(String password) {
        if (password == null || password.length() < 8 || password.length() > 128) {
            throw new ApiException(400, "WEAK_PASSWORD", "Password must be 8 to 128 characters");
        }
    }

    /** Creates user + business + OWNER membership in one transaction. */
    @Transactional
    public Tokens register(String displayName, String rawLogin, String password, String deviceId) {
        String login = LoginNormalizer.normalize(rawLogin);
        if (LoginNormalizer.isPhone(login) && !props.phoneLoginEnabled()) {
            throw new ApiException(400, "PHONE_NOT_SUPPORTED", "Phone sign-up needs SMS verification, not available yet");
        }
        checkPassword(password);
        String name = displayName == null ? "" : displayName.strip();
        if (name.isEmpty() || name.length() > 80) {
            throw new ApiException(400, "VALIDATION_FAILED", "Name is required", Map.of("fields", java.util.List.of("displayName")));
        }
        UUID userId = UUID.randomUUID();
        UUID businessId = UUID.randomUUID();
        int inserted = db.sql("""
                insert into users(id, login, display_name, password_hash) values (?,?,?,?)
                on conflict (login) do nothing""")
                .params(userId, login, name, encoder.encode(password)).update();
        if (inserted == 0) {
            throw new ApiException(409, "LOGIN_TAKEN", "An account already exists for this identifier");
        }
        db.sql("insert into businesses(id, owner_id) values (?,?)").params(businessId, userId).update();
        db.sql("insert into memberships(user_id, business_id, role) values (?,?, 'OWNER')").params(userId, businessId).update();
        audit(businessId, userId, "REGISTER");
        return issue(userId, businessId, UUID.randomUUID(), deviceId);
    }

    @Transactional
    public Tokens login(String rawLogin, String password, String deviceId) {
        String login;
        try {
            login = LoginNormalizer.normalize(rawLogin);
        } catch (ApiException e) {
            throw badCredentials();
        }
        Optional<UserRow> user = db.sql("select id, password_hash, status from users where login = ?")
                .param(login).query(UserRow.class).optional();
        // Always hash once so response time does not reveal whether the account exists.
        boolean ok = encoder.matches(password == null ? "" : password, user.map(UserRow::passwordHash).orElse(dummyHash));
        if (user.isEmpty() || !ok || !"ACTIVE".equals(user.get().status())) {
            throw badCredentials();
        }
        UUID userId = user.get().id();
        UUID businessId = businessOf(userId);
        audit(businessId, userId, "LOGIN");
        return issue(userId, businessId, UUID.randomUUID(), deviceId);
    }

    /**
     * Rotates a refresh token. Presenting an already-rotated or revoked token is treated as theft:
     * the whole family is revoked.
     */
    @Transactional(noRollbackFor = ApiException.class)
    public Tokens refresh(String refreshToken) {
        if (refreshToken == null || refreshToken.isBlank()) throw sessionExpired();
        var row = db.sql("""
                select id, user_id, family_id, device_id, expires_at, revoked_at
                from refresh_sessions where token_hash = ? for update""")
                .param(TokenService.sha256(refreshToken)).query().listOfRows().stream().findFirst().orElse(null);
        if (row == null) throw sessionExpired();
        UUID id = (UUID) row.get("id");
        UUID family = (UUID) row.get("family_id");
        UUID userId = (UUID) row.get("user_id");
        if (row.get("revoked_at") != null) {
            revokeFamily(family);
            log.warn("Refresh token reuse detected; family revoked (user {})", userId);
            audit(null, userId, "REFRESH_REUSE");
            throw sessionExpired();
        }
        if (((Timestamp) row.get("expires_at")).toInstant().isBefore(clock.instant())) {
            throw sessionExpired();
        }
        Tokens next = issue(userId, businessOf(userId), family, (String) row.get("device_id"));
        db.sql("""
                update refresh_sessions set revoked_at = now(),
                  replaced_by = (select id from refresh_sessions where token_hash = ?) where id = ?""")
                .params(TokenService.sha256(next.refreshToken()), id).update();
        return next;
    }

    /** Idempotent: an unknown or already revoked token is a no-op (204 either way, nothing to probe). */
    @Transactional
    public void logout(String refreshToken) {
        if (refreshToken == null || refreshToken.isBlank()) return;
        var row = db.sql("select family_id, user_id from refresh_sessions where token_hash = ? and revoked_at is null")
                .param(TokenService.sha256(refreshToken)).query().listOfRows().stream().findFirst().orElse(null);
        if (row == null) return;
        revokeFamily((UUID) row.get("family_id"));
        UUID userId = (UUID) row.get("user_id");
        audit(businessOf(userId), userId, "LOGOUT");
    }

    public Me me(UUID userId) {
        return db.sql("""
                select u.id as user_id, u.display_name, u.login, b.id as business_id,
                       b.onboarded_at is not null as onboarded, b.trade, b.language
                from users u join memberships m on m.user_id = u.id join businesses b on b.id = m.business_id
                where u.id = ?""").param(userId).query(Me.class).optional()
                .orElseThrow(AuthService::sessionExpired);
    }

    /** Neutral: same result whether or not the account exists or a channel is configured. */
    @Transactional
    public void forgot(String rawLogin) {
        String login;
        try {
            login = LoginNormalizer.normalize(rawLogin);
        } catch (ApiException e) {
            return;
        }
        Optional<UUID> user = db.sql("select id from users where login = ? and status = 'ACTIVE'")
                .param(login).query(UUID.class).optional();
        if (user.isEmpty()) return;
        db.sql("update reset_challenges set used_at = now() where user_id = ? and used_at is null")
                .param(user.get()).update();
        UUID challenge = UUID.randomUUID();
        String code = TokenService.newOtp();
        db.sql("insert into reset_challenges(id, user_id, code_hash, expires_at) values (?,?,?,?)")
                .params(challenge, user.get(), tokens.otpHash(challenge, code),
                        Timestamp.from(clock.instant().plus(props.otpTtl())))
                .update();
        otp.send(login, code);
    }

    @Transactional(noRollbackFor = ApiException.class)
    public void reset(String rawLogin, String code, String newPassword) {
        checkPassword(newPassword);
        String login;
        try {
            login = LoginNormalizer.normalize(rawLogin);
        } catch (ApiException e) {
            throw invalidCode();
        }
        var row = db.sql("""
                select c.id, c.user_id, c.attempts, c.expires_at from reset_challenges c join users u on u.id = c.user_id
                where u.login = ? and c.used_at is null order by c.created_at desc limit 1 for update of c""")
                .param(login).query().listOfRows().stream().findFirst().orElse(null);
        if (row == null) throw invalidCode();
        UUID id = (UUID) row.get("id");
        if ((int) row.get("attempts") >= props.otpMaxAttempts()
                || ((Timestamp) row.get("expires_at")).toInstant().isBefore(clock.instant())) {
            db.sql("update reset_challenges set used_at = now() where id = ?").param(id).update();
            throw invalidCode();
        }
        if (code == null || !java.security.MessageDigest.isEqual(
                tokens.otpHash(id, code).getBytes(), tokenHash(id))) {
            db.sql("update reset_challenges set attempts = attempts + 1 where id = ?").param(id).update();
            throw invalidCode();
        }
        UUID userId = (UUID) row.get("user_id");
        db.sql("update reset_challenges set used_at = now() where id = ?").param(id).update();
        db.sql("update users set password_hash = ? where id = ?").params(encoder.encode(newPassword), userId).update();
        db.sql("update refresh_sessions set revoked_at = now() where user_id = ? and revoked_at is null").param(userId).update();
        audit(null, userId, "PASSWORD_RESET");
    }

    /** Policy: every other session is revoked; this device gets a fresh token pair (new family). */
    @Transactional
    public Tokens changePassword(UUID userId, UUID businessId, String current, String next, String deviceId) {
        checkPassword(next);
        String hash = db.sql("select password_hash from users where id = ?").param(userId).query(String.class).single();
        if (current == null || !encoder.matches(current, hash)) {
            throw new ApiException(400, "WRONG_PASSWORD", "Current password is incorrect");
        }
        db.sql("update users set password_hash = ? where id = ?").params(encoder.encode(next), userId).update();
        db.sql("update refresh_sessions set revoked_at = now() where user_id = ? and revoked_at is null").param(userId).update();
        audit(businessId, userId, "PASSWORD_CHANGE");
        return issue(userId, businessId, UUID.randomUUID(), deviceId);
    }

    private byte[] tokenHash(UUID challengeId) {
        return db.sql("select code_hash from reset_challenges where id = ?").param(challengeId)
                .query(String.class).single().getBytes();
    }

    private Tokens issue(UUID userId, UUID businessId, UUID family, String deviceId) {
        String refresh = TokenService.newRefreshToken();
        Instant expires = clock.instant().plus(props.refreshTtl());
        db.sql("""
                insert into refresh_sessions(id, user_id, token_hash, family_id, device_id, expires_at)
                values (?,?,?,?,?,?)""")
                .params(UUID.randomUUID(), userId, TokenService.sha256(refresh), family,
                        deviceId == null ? null : deviceId.substring(0, Math.min(64, deviceId.length())),
                        Timestamp.from(expires))
                .update();
        return new Tokens(tokens.accessToken(userId, businessId, family), props.accessTtl().toSeconds(), refresh, me(userId));
    }

    private UUID businessOf(UUID userId) {
        return db.sql("select business_id from memberships where user_id = ? limit 1")
                .param(userId).query(UUID.class).single();
    }

    private void revokeFamily(UUID family) {
        db.sql("update refresh_sessions set revoked_at = coalesce(revoked_at, now()) where family_id = ?")
                .param(family).update();
    }

    private void audit(UUID businessId, UUID userId, String action) {
        db.sql("insert into audit_events(business_id, actor_user_id, action) values (?,?,?)")
                .params(businessId, userId, action).update();
    }

    private static ApiException badCredentials() {
        return new ApiException(401, "BAD_CREDENTIALS", "Wrong identifier or password");
    }

    private static ApiException sessionExpired() {
        return new ApiException(401, "SESSION_EXPIRED", "Session expired, please sign in again");
    }

    private static ApiException invalidCode() {
        return new ApiException(400, "INVALID_CODE", "Invalid or expired code");
    }
}
