package tn.karneti.support;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tn.karneti.TestcontainersConfiguration;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/** Base for API tests: real PostgreSQL, helpers to register a merchant and call with its token. */
@Import({TestcontainersConfiguration.class, FakeStt.Config.class})
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
public abstract class ApiTestSupport {

    @Autowired protected MockMvc mvc;
    protected final JsonMapper json = JsonMapper.builder().build();

    public record Account(String token, String userId, String businessId) {}

    protected Account merchant() throws Exception {
        String login = "m" + UUID.randomUUID().toString().substring(0, 12) + "@example.test";
        String body = mvc.perform(post("/api/v1/auth/register").contentType(MediaType.APPLICATION_JSON)
                        .with(r -> { r.setRemoteAddr(UUID.randomUUID().toString()); return r; })
                        .content(json.writeValueAsString(Map.of("displayName", "Nassim", "login", login, "password", "motdepasse1"))))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        JsonNode t = json.readTree(body);
        return new Account(t.get("accessToken").asString(), t.get("me").get("userId").asString(), t.get("me").get("businessId").asString());
    }

    protected ResultActions call(Account a, MockHttpServletRequestBuilder req, Object body) throws Exception {
        req.header("Authorization", "Bearer " + a.token());
        if (body != null) req.contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(body));
        return mvc.perform(req);
    }

    protected JsonNode read(ResultActions r) throws Exception {
        return json.readTree(r.andReturn().getResponse().getContentAsString());
    }
}
