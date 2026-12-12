package tn.karneti.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.options;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import jakarta.servlet.http.Cookie;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import tn.karneti.TestcontainersConfiguration;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

@Import({TestcontainersConfiguration.class, AuthApiTest.Outbox.class})
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@ExtendWith(OutputCaptureExtension.class)
class AuthApiTest {

    @TestConfiguration
    static class Outbox {
        static final List<String[]> SENT = new CopyOnWriteArrayList<>();

        @Bean
        @Primary
        OtpSender recordingSender() {
            return (login, code) -> {
                SENT.add(new String[] {login, code});
                return true;
            };
        }
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired JwtEncoder encoder;
    final JsonMapper json = JsonMapper.builder().build();

    String email() {
        return "user" + UUID.randomUUID().toString().substring(0, 8) + "@example.test";
    }

    ResultActions postJson(String path, Object body) throws Exception {
        return mvc.perform(post(path).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(body))
                .with(r -> { r.setRemoteAddr("10.0.0." + (int) (Math.random() * 250)); return r; }));
    }

    JsonNode body(ResultActions r) throws Exception {
        return json.readTree(r.andReturn().getResponse().getContentAsString());
    }

    JsonNode register(String login) throws Exception {
        return body(postJson("/api/v1/auth/register", Map.of("displayName", "Nassim", "login", login, "password", "motdepasse1"))
                .andExpect(status().isCreated()));
    }

    @Test
    void registerCreatesOwnerBusinessAtomicallyAndMeWorks() throws Exception {
        String login = "  " + email().toUpperCase() + " ";
        JsonNode t = register(login);
        assertThat(t.get("refreshToken").asString()).isNotBlank();
        mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + t.get("accessToken").asString()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.login").value(login.trim().toLowerCase()))
                .andExpect(jsonPath("$.onboarded").value(false));
        UUID uid = UUID.fromString(t.get("me").get("userId").asString());
        assertThat(jdbc.queryForObject("select role from memberships where user_id = ?", String.class, uid)).isEqualTo("OWNER");
        assertThat(jdbc.queryForObject("select password_hash from users where id = ?", String.class, uid)).startsWith("{bcrypt}");
    }

    @Test
    void duplicateLoginWeakPasswordAndPhoneWithoutSms() throws Exception {
        String login = email();
        register(login);
        postJson("/api/v1/auth/register", Map.of("displayName", "X", "login", login, "password", "motdepasse1"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("LOGIN_TAKEN"));
        postJson("/api/v1/auth/register", Map.of("displayName", "X", "login", email(), "password", "court"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("WEAK_PASSWORD"));
        postJson("/api/v1/auth/register", Map.of("displayName", "X", "login", "20 123 456", "password", "motdepasse1"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("PHONE_NOT_SUPPORTED"));
    }

    @Test
    void loginIsNeutralOnUnknownUserAndWrongPassword() throws Exception {
        String login = email();
        register(login);
        postJson("/api/v1/auth/login", Map.of("login", login, "password", "mauvais-mdp"))
                .andExpect(status().isUnauthorized()).andExpect(jsonPath("$.code").value("BAD_CREDENTIALS"));
        postJson("/api/v1/auth/login", Map.of("login", email(), "password", "motdepasse1"))
                .andExpect(status().isUnauthorized()).andExpect(jsonPath("$.code").value("BAD_CREDENTIALS"));
        postJson("/api/v1/auth/login", Map.of("login", login, "password", "motdepasse1")).andExpect(status().isOk());
    }

    @Test
    void refreshRotatesAndReuseRevokesFamily() throws Exception {
        JsonNode t = register(email());
        String r1 = t.get("refreshToken").asString();
        String r2 = body(postJson("/api/v1/auth/refresh", Map.of("refreshToken", r1)).andExpect(status().isOk()))
                .get("refreshToken").asString();
        assertThat(r2).isNotEqualTo(r1);
        // Replaying r1 = theft: family revoked, so r2 dies too.
        postJson("/api/v1/auth/refresh", Map.of("refreshToken", r1)).andExpect(status().isUnauthorized());
        postJson("/api/v1/auth/refresh", Map.of("refreshToken", r2)).andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("SESSION_EXPIRED"));
    }

    @Test
    void logoutRevokesRefreshAndAccessAtOnceIdempotentlyAndIsAudited() throws Exception {
        JsonNode t = register(email());
        String r = t.get("refreshToken").asString();
        String access = t.get("accessToken").asString();
        String user = t.get("me").get("userId").asString();
        mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + access)).andExpect(status().isOk());
        postJson("/api/v1/auth/logout", Map.of("refreshToken", r)).andExpect(status().isNoContent());
        postJson("/api/v1/auth/refresh", Map.of("refreshToken", r)).andExpect(status().isUnauthorized());
        // The 15-minute access token stops working immediately too.
        mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + access)).andExpect(status().isUnauthorized());
        postJson("/api/v1/auth/logout", Map.of("refreshToken", r)).andExpect(status().isNoContent());
        postJson("/api/v1/auth/logout", Map.of("refreshToken", "unknown")).andExpect(status().isNoContent());
        assertThat(jdbc.queryForObject("select count(*) from audit_events where actor_user_id = ?::uuid and action = 'LOGOUT'",
                Integer.class, user)).isEqualTo(1);
        // Nothing secret in the journal.
        assertThat(jdbc.queryForList("select coalesce(details::text, '') from audit_events where actor_user_id = ?::uuid",
                String.class, user)).noneMatch(d -> d.contains(r));
    }

    @Test
    void anotherDeviceStaysSignedInAfterThisOneLogsOut() throws Exception {
        String login = email();
        register(login);
        JsonNode other = body(postJson("/api/v1/auth/login", Map.of("login", login, "password", "motdepasse1"))
                .andExpect(status().isOk()));
        JsonNode mine = body(postJson("/api/v1/auth/login", Map.of("login", login, "password", "motdepasse1"))
                .andExpect(status().isOk()));
        postJson("/api/v1/auth/logout", Map.of("refreshToken", mine.get("refreshToken").asString()))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + other.get("accessToken").asString()))
                .andExpect(status().isOk());
    }

    @Test
    void webUsesHttpOnlyCookieAndRequiresClientHeader() throws Exception {
        var res = mvc.perform(post("/api/v1/auth/register").header("X-Karneti-Client", "web")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(Map.of("displayName", "N", "login", email(), "password", "motdepasse1"))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.refreshToken").doesNotExist())
                .andReturn().getResponse();
        String setCookie = res.getHeader("Set-Cookie");
        assertThat(setCookie).contains("HttpOnly").contains("SameSite=Strict").contains("Path=/api/v1/auth");
        String value = setCookie.substring("karneti_rt=".length(), setCookie.indexOf(';'));
        // Cross-site POST carrying the cookie but not the header is refused.
        mvc.perform(post("/api/v1/auth/refresh").cookie(new Cookie("karneti_rt", value)))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("CSRF_REJECTED"));
        mvc.perform(post("/api/v1/auth/refresh").cookie(new Cookie("karneti_rt", value)).header("X-Karneti-Client", "web"))
                .andExpect(status().isOk()).andExpect(header().exists("Set-Cookie"));
    }

    @Test
    void corsAllowsOnlyConfiguredOrigin() throws Exception {
        mvc.perform(options("/api/v1/auth/login").header("Origin", "http://localhost:5173")
                        .header("Access-Control-Request-Method", "POST"))
                .andExpect(header().string("Access-Control-Allow-Origin", "http://localhost:5173"));
        mvc.perform(options("/api/v1/auth/login").header("Origin", "https://evil.example")
                        .header("Access-Control-Request-Method", "POST"))
                .andExpect(status().isForbidden());
    }

    @Test
    void forgotIsNeutralAndResetIsSingleUse(CapturedOutput output) throws Exception {
        String login = email();
        register(login);
        Outbox.SENT.clear();
        postJson("/api/v1/auth/password/forgot", Map.of("login", login)).andExpect(status().isAccepted());
        postJson("/api/v1/auth/password/forgot", Map.of("login", email())).andExpect(status().isAccepted());
        assertThat(Outbox.SENT).hasSize(1);
        String code = Outbox.SENT.get(0)[1];
        assertThat(output.getAll()).doesNotContain(code);

        postJson("/api/v1/auth/password/reset", Map.of("login", login, "code", "000000".equals(code) ? "111111" : "000000", "newPassword", "nouveau-mdp"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("INVALID_CODE"));
        postJson("/api/v1/auth/password/reset", Map.of("login", login, "code", code, "newPassword", "nouveau-mdp"))
                .andExpect(status().isNoContent());
        // Replay is refused.
        postJson("/api/v1/auth/password/reset", Map.of("login", login, "code", code, "newPassword", "autre-mdp-1"))
                .andExpect(status().isBadRequest());
        postJson("/api/v1/auth/login", Map.of("login", login, "password", "nouveau-mdp")).andExpect(status().isOk());
    }

    @Test
    void expiredOrBruteForcedCodeIsRefused() throws Exception {
        String login = email();
        register(login);
        Outbox.SENT.clear();
        postJson("/api/v1/auth/password/forgot", Map.of("login", login));
        String code = Outbox.SENT.get(0)[1];
        jdbc.update("update reset_challenges c set expires_at = ? from users u where u.id = c.user_id and u.login = ?",
                Timestamp.from(Instant.now().minusSeconds(1)), login);
        postJson("/api/v1/auth/password/reset", Map.of("login", login, "code", code, "newPassword", "nouveau-mdp"))
                .andExpect(status().isBadRequest());

        Outbox.SENT.clear();
        postJson("/api/v1/auth/password/forgot", Map.of("login", login));
        String code2 = Outbox.SENT.get(0)[1];
        String wrong = code2.equals("123456") ? "654321" : "123456";
        for (int i = 0; i < 5; i++) {
            postJson("/api/v1/auth/password/reset", Map.of("login", login, "code", wrong, "newPassword", "nouveau-mdp"));
        }
        postJson("/api/v1/auth/password/reset", Map.of("login", login, "code", code2, "newPassword", "nouveau-mdp"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void forgedWrongAudienceOrUnsignedTokensAreRejected() throws Exception {
        JsonNode t = register(email());
        String access = t.get("accessToken").asString();
        String tampered = access.substring(0, access.length() - 4) + "AAAA";
        mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + tampered)).andExpect(status().isUnauthorized());
        var claims = JwtClaimsSet.builder().issuer("https://api.karneti.local").audience(List.of("other-app"))
                .subject(t.get("me").get("userId").asString()).claim("bid", t.get("me").get("businessId").asString())
                .expiresAt(Instant.now().plusSeconds(60)).build();
        String wrongAud = encoder.encode(JwtEncoderParameters.from(JwsHeader.with(MacAlgorithm.HS256).build(), claims)).getTokenValue();
        mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + wrongAud)).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/auth/me")).andExpect(status().isUnauthorized());
    }

    @Test
    void changePasswordRevokesOtherSessionsAndKeepsThisDevice() throws Exception {
        String login = email();
        JsonNode t = register(login);
        JsonNode other = json.readTree(postJson("/api/v1/auth/login", Map.of("login", login, "password", "motdepasse1"))
                .andReturn().getResponse().getContentAsString());
        String bearer = "Bearer " + t.get("accessToken").asString();
        mvc.perform(post("/api/v1/auth/password/change").header("Authorization", bearer).contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(Map.of("currentPassword", "faux-mdp-123", "newPassword", "nouveau-mdp"))))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("WRONG_PASSWORD"));
        JsonNode fresh = json.readTree(mvc.perform(post("/api/v1/auth/password/change").header("Authorization", bearer)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(Map.of("currentPassword", "motdepasse1", "newPassword", "nouveau-mdp"))))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString());
        postJson("/api/v1/auth/refresh", Map.of("refreshToken", t.get("refreshToken").asString())).andExpect(status().isUnauthorized());
        postJson("/api/v1/auth/refresh", Map.of("refreshToken", other.get("refreshToken").asString())).andExpect(status().isUnauthorized());
        postJson("/api/v1/auth/refresh", Map.of("refreshToken", fresh.get("refreshToken").asString())).andExpect(status().isOk());
        postJson("/api/v1/auth/login", Map.of("login", login, "password", "motdepasse1")).andExpect(status().isUnauthorized());
        postJson("/api/v1/auth/login", Map.of("login", login, "password", "nouveau-mdp")).andExpect(status().isOk());
    }

    @Test
    void loginRateLimited() throws Exception {
        String login = email();
        int last = 0;
        for (int i = 0; i < 12; i++) {
            last = postJson("/api/v1/auth/login", Map.of("login", login, "password", "x")).andReturn().getResponse().getStatus();
        }
        assertThat(last).isEqualTo(429);
    }
}
