package tn.karneti.dashboard;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.Map;
import java.util.UUID;
import org.hamcrest.Matchers;
import org.junit.jupiter.api.Test;
import tn.karneti.support.ApiTestSupport;

class DashboardApiTest extends ApiTestSupport {

    String customer(Account a, String name) throws Exception {
        String id = UUID.randomUUID().toString();
        call(a, post("/api/v1/customers"), Map.of("id", id, "name", name)).andExpect(status().isCreated());
        return id;
    }

    void op(Account a, String c, String kind, String amount) throws Exception {
        call(a, post("/api/v1/customers/" + c + "/" + kind), Map.of("operationId", UUID.randomUUID().toString(),
                "amount", amount, "occurredAt", "2026-12-11T09:41:00Z")).andExpect(status().isCreated());
    }

    @Test
    void emptyBusiness() throws Exception {
        Account a = merchant();
        call(a, get("/api/v1/dashboard"), null).andExpect(status().isOk())
                .andExpect(jsonPath("$.totalOwed").value("0.000"))
                .andExpect(jsonPath("$.debtors").value(0))
                .andExpect(jsonPath("$.recent").isEmpty())
                .andExpect(jsonPath("$.settings.limitEnabled").value(false));
    }

    @Test
    void exactSumCountRecentAndIsolation() throws Exception {
        Account a = merchant();
        String ahmed = customer(a, "Ahmed");
        String mohamed = customer(a, "Mohamed");
        String salah = customer(a, "Salah");
        customer(a, "Amira");
        op(a, ahmed, "credits", "75.000");
        op(a, mohamed, "credits", "99.500");
        op(a, salah, "credits", "105.001");
        op(a, salah, "payments", "0.001");
        call(a, get("/api/v1/dashboard"), null)
                .andExpect(jsonPath("$.totalOwed").value("279.500"))
                .andExpect(jsonPath("$.debtors").value(3))
                .andExpect(jsonPath("$.recent.length()").value(4))
                .andExpect(jsonPath("$.recent[0].name").value("Salah"))
                .andExpect(jsonPath("$.recent[0].balance").value("105.000"));

        // Paying in full removes a debtor; settings come along for the alert rule.
        op(a, ahmed, "payments", "75.000");
        long v = read(call(a, get("/api/v1/business/settings"), null)).get("version").asLong();
        call(a, patch("/api/v1/business/settings"), Map.of("version", v, "limitEnabled", true, "limitAmount", "100.000"));
        call(a, get("/api/v1/dashboard"), null)
                .andExpect(jsonPath("$.totalOwed").value("204.500"))
                .andExpect(jsonPath("$.debtors").value(2))
                .andExpect(jsonPath("$.recent[0].name").value("Ahmed"))
                .andExpect(jsonPath("$.settings.limitEnabled").value(true))
                .andExpect(jsonPath("$.settings.limitAmount").value("100.000"));

        Account b = merchant();
        call(b, get("/api/v1/dashboard"), null)
                .andExpect(jsonPath("$.totalOwed").value("0.000"))
                .andExpect(jsonPath("$.recent[*].name", Matchers.not(Matchers.hasItem("Ahmed"))));
    }
}
