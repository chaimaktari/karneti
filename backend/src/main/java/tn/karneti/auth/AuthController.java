package tn.karneti.auth;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Duration;
import java.util.Arrays;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseCookie;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import tn.karneti.common.ApiException;

/**
 * Native clients get the refresh token in the body (stored in the OS vault).
 * Web clients send X-Karneti-Client: web and get it as an HttpOnly SameSite=Strict cookie;
 * cookie-based calls require that header, which a cross-site form cannot set (CSRF guard).
 */
@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    static final String WEB_HEADER = "X-Karneti-Client";
    static final String COOKIE = "karneti_rt";

    public record RegisterRequest(@NotNull @Size(max = 80) String displayName, @NotNull @Size(max = 254) String login,
                                  @NotNull @Size(max = 128) String password, @Size(max = 64) String deviceId) {}
    public record LoginRequest(@NotNull @Size(max = 254) String login, @NotNull @Size(max = 128) String password,
                               @Size(max = 64) String deviceId) {}
    public record RefreshRequest(@Size(max = 128) String refreshToken) {}
    public record ForgotRequest(@NotNull @Size(max = 254) String login) {}
    public record ResetRequest(@NotNull @Size(max = 254) String login, @NotNull @Size(max = 12) String code,
                               @NotNull @Size(max = 128) String newPassword) {}
    public record ChangeRequest(@NotNull @Size(max = 128) String currentPassword, @NotNull @Size(max = 128) String newPassword,
                                @Size(max = 64) String deviceId) {}

    private final AuthService auth;
    private final RateLimiter limiter;
    private final AuthProperties props;

    public AuthController(AuthService auth, RateLimiter limiter, AuthProperties props) {
        this.auth = auth;
        this.limiter = limiter;
        this.props = props;
    }

    @PostMapping("/register")
    @ResponseStatus(HttpStatus.CREATED)
    AuthService.Tokens register(@jakarta.validation.Valid @RequestBody RegisterRequest r, HttpServletRequest req, HttpServletResponse res) {
        limiter.check("register:" + req.getRemoteAddr(), 10, 3600);
        return deliver(auth.register(r.displayName(), r.login(), r.password(), r.deviceId()), req, res);
    }

    @PostMapping("/login")
    AuthService.Tokens login(@jakarta.validation.Valid @RequestBody LoginRequest r, HttpServletRequest req, HttpServletResponse res) {
        limiter.check("login-ip:" + req.getRemoteAddr(), 30, 300);
        limiter.check("login-id:" + r.login().trim().toLowerCase(), 10, 300);
        return deliver(auth.login(r.login(), r.password(), r.deviceId()), req, res);
    }

    @PostMapping("/refresh")
    AuthService.Tokens refresh(@RequestBody(required = false) RefreshRequest r, HttpServletRequest req, HttpServletResponse res) {
        limiter.check("refresh:" + req.getRemoteAddr(), 60, 60);
        return deliver(auth.refresh(refreshToken(r, req)), req, res);
    }

    @PostMapping("/logout")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void logout(@RequestBody(required = false) RefreshRequest r, HttpServletRequest req, HttpServletResponse res) {
        auth.logout(refreshToken(r, req));
        if (isWeb(req)) res.addHeader(HttpHeaders.SET_COOKIE, cookie("", Duration.ZERO));
    }

    @GetMapping("/me")
    AuthService.Me me() {
        return auth.me(CurrentUser.get().userId());
    }

    @PostMapping("/password/forgot")
    @ResponseStatus(HttpStatus.ACCEPTED)
    void forgot(@jakarta.validation.Valid @RequestBody ForgotRequest r, HttpServletRequest req) {
        limiter.check("forgot-ip:" + req.getRemoteAddr(), 10, 3600);
        limiter.check("forgot-id:" + r.login().trim().toLowerCase(), 3, 900);
        auth.forgot(r.login());
    }

    @PostMapping("/password/reset")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void reset(@jakarta.validation.Valid @RequestBody ResetRequest r, HttpServletRequest req) {
        limiter.check("reset-ip:" + req.getRemoteAddr(), 20, 900);
        auth.reset(r.login(), r.code(), r.newPassword());
    }

    @PostMapping("/password/change")
    AuthService.Tokens change(@jakarta.validation.Valid @RequestBody ChangeRequest r, HttpServletRequest req, HttpServletResponse res) {
        CurrentUser u = CurrentUser.get();
        limiter.check("change:" + u.userId(), 10, 900);
        return deliver(auth.changePassword(u.userId(), u.businessId(), r.currentPassword(), r.newPassword(), r.deviceId()), req, res);
    }

    private static boolean isWeb(HttpServletRequest req) {
        return "web".equals(req.getHeader(WEB_HEADER));
    }

    private String refreshToken(RefreshRequest body, HttpServletRequest req) {
        if (body != null && body.refreshToken() != null) return body.refreshToken();
        String fromCookie = req.getCookies() == null ? null : Arrays.stream(req.getCookies())
                .filter(c -> COOKIE.equals(c.getName())).map(jakarta.servlet.http.Cookie::getValue).findFirst().orElse(null);
        if (fromCookie != null && !isWeb(req)) {
            throw new ApiException(403, "CSRF_REJECTED", "Missing client header");
        }
        return fromCookie;
    }

    private AuthService.Tokens deliver(AuthService.Tokens t, HttpServletRequest req, HttpServletResponse res) {
        if (!isWeb(req)) return t;
        res.addHeader(HttpHeaders.SET_COOKIE, cookie(t.refreshToken(), props.refreshTtl()));
        return new AuthService.Tokens(t.accessToken(), t.expiresIn(), null, t.me());
    }

    private String cookie(String value, Duration maxAge) {
        return ResponseCookie.from(COOKIE, value).httpOnly(true).secure(props.cookieSecure()).sameSite("Strict")
                .path("/api/v1/auth").maxAge(maxAge).build().toString();
    }
}
