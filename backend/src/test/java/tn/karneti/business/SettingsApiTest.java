package tn.karneti.business;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import tn.karneti.support.ApiTestSupport;

class SettingsApiTest extends ApiTestSupport {

    @Autowired JdbcTemplate jdbc;

    long version(Account a) throws Exception {
        return read(call(a, get("/api/v1/business/settings"), null)).get("version").asLong();
    }

    @Test
    void tradeChangeKeepsNotesAndSwitchesLexicon() throws Exception {
        Account a = merchant();
        call(a, post("/api/v1/onboarding"), Map.of("trade", "GROCERY", "language", "fr"));
        String c = UUID.randomUUID().toString();
        call(a, post("/api/v1/customers"), Map.of("id", c, "name", "Sami")).andExpect(status().isCreated());
        call(a, post("/api/v1/customers/" + c + "/credits"), Map.of("operationId", UUID.randomUUID().toString(),
                "amount", "12.500", "note", "2 kg tomates", "occurredAt", "2026-12-11T09:41:00Z"))
                .andExpect(status().isCreated());

        call(a, patch("/api/v1/business/settings"), Map.of("version", version(a), "trade", "MECHANIC"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.trade").value("MECHANIC"));
        call(a, get("/api/v1/customers/" + c + "/entries"), null)
                .andExpect(jsonPath("$.items[0].note").value("2 kg tomates"))
                .andExpect(jsonPath("$.items[0].amount").value("12.500"));
        call(a, get("/api/v1/lexicon"), null).andExpect(jsonPath("$.trade").value("MECHANIC"));
    }

    @Test
    void languagePersistsAcrossDevices() throws Exception {
        Account a = merchant();
        call(a, post("/api/v1/onboarding"), Map.of("trade", "GROCERY", "language", "fr"));
        call(a, patch("/api/v1/business/settings"), Map.of("version", version(a), "language", "ar"))
                .andExpect(status().isOk());
        call(a, get("/api/v1/auth/me"), null).andExpect(jsonPath("$.language").value("ar"));
        call(a, patch("/api/v1/business/settings"), Map.of("version", version(a), "language", "en"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void staleVersionAndInvalidLimitRejected() throws Exception {
        Account a = merchant();
        long v = version(a);
        call(a, patch("/api/v1/business/settings"), Map.of("version", v, "limitEnabled", true, "limitAmount", "80.000"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.limitAmount").value("80.000"));
        call(a, patch("/api/v1/business/settings"), Map.of("version", v, "limitEnabled", false))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("VERSION_CONFLICT"))
                .andExpect(jsonPath("$.currentVersion").value(v + 1));
        call(a, patch("/api/v1/business/settings"), Map.of("version", v + 1, "limitAmount", "0.000"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("INVALID_AMOUNT"));
        call(a, get("/api/v1/business/settings"), null).andExpect(jsonPath("$.limitEnabled").value(true));
    }

    @Test
    void onlyAMemberOwnerMayChangeSettings() throws Exception {
        Account a = merchant(), b = merchant();
        long vb = version(b);
        // The business always comes from the token: a's patch never reaches b.
        call(a, patch("/api/v1/business/settings"), Map.of("version", version(a), "trade", "CLOTHING"))
                .andExpect(status().isOk());
        call(b, get("/api/v1/business/settings"), null).andExpect(jsonPath("$.version").value(vb));
        jdbc.update("delete from memberships where user_id = ?::uuid", a.userId());
        call(a, patch("/api/v1/business/settings"), Map.of("version", version(a), "trade", "OTHER"))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }
}
