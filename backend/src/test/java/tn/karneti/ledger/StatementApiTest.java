package tn.karneti.ledger;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.HashMap;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;
import tn.karneti.support.ApiTestSupport;

class StatementApiTest extends ApiTestSupport {

    String customer(Account a, String name) throws Exception {
        String id = UUID.randomUUID().toString();
        call(a, post("/api/v1/customers"), Map.of("id", id, "name", name)).andExpect(status().isCreated());
        return id;
    }

    String op(Account a, String customer, String kind, String amount, String at, String note) throws Exception {
        var body = new HashMap<String, Object>(Map.of("operationId", UUID.randomUUID().toString(), "amount", amount,
                "occurredAt", at));
        if (note != null) body.put("note", note);
        return read(call(a, post("/api/v1/customers/" + customer + "/" + kind), body).andExpect(status().isCreated()))
                .get("entry").get("id").asString();
    }

    ResultActions statement(Account a, String customer, String query) throws Exception {
        return call(a, get("/api/v1/customers/" + customer + "/statement" + query), null);
    }

    @Test
    void ahmedPurchases115Payments20Balance95() throws Exception {
        Account a = merchant();
        String ahmed = customer(a, "Ahmed");
        op(a, ahmed, "credits", "75.000", "2026-12-01T09:00:00Z", "2 kg tomates");
        op(a, ahmed, "credits", "40.000", "2026-12-05T09:00:00Z", null);
        op(a, ahmed, "payments", "20.000", "2026-12-08T09:00:00Z", null);
        String other = customer(a, "Sami");
        op(a, other, "credits", "9.000", "2026-12-02T09:00:00Z", null);

        String body = statement(a, ahmed, "").andExpect(status().isOk())
                .andExpect(jsonPath("$.customerName").value("Ahmed"))
                .andExpect(jsonPath("$.openingBalance").value("0.000"))
                .andExpect(jsonPath("$.totals.credits").value("115.000"))
                .andExpect(jsonPath("$.totals.payments").value("20.000"))
                .andExpect(jsonPath("$.totals.corrections").value("0.000"))
                .andExpect(jsonPath("$.closingBalance").value("95.000"))
                .andExpect(jsonPath("$.currentBalance").value("95.000"))
                .andExpect(jsonPath("$.lines.length()").value(3))
                .andExpect(jsonPath("$.lines[0].note").value("2 kg tomates"))
                .andExpect(jsonPath("$.lines[2].type").value("PAYMENT"))
                .andExpect(jsonPath("$.lines[2].balance").value("95.000"))
                .andExpect(jsonPath("$.truncated").value(false))
                .andReturn().getResponse().getContentAsString();
        // Only Ahmed's lines; no audio, no links.
        assertThat(body).doesNotContain("Sami").doesNotContain("9.000").doesNotContain("voice").doesNotContain("http");
    }

    @Test
    void correctionsAreExplicitAndPeriodsCarryTheOpeningBalance() throws Exception {
        Account a = merchant();
        String c = customer(a, "Ahmed");
        op(a, c, "credits", "75.000", "2026-12-01T09:00:00Z", null);
        String wrong = op(a, c, "credits", "40.000", "2026-12-05T09:00:00Z", null);
        call(a, post("/api/v1/entries/" + wrong + "/reversal"), Map.of("operationId", UUID.randomUUID().toString(),
                "reason", "Erreur de saisie", "occurredAt", "2026-12-06T09:00:00Z")).andExpect(status().isCreated());
        op(a, c, "payments", "20.000", "2026-12-08T09:00:00Z", null);

        statement(a, c, "").andExpect(jsonPath("$.totals.credits").value("115.000"))
                .andExpect(jsonPath("$.totals.corrections").value("40.000"))
                .andExpect(jsonPath("$.closingBalance").value("55.000"))
                .andExpect(jsonPath("$.lines[1].reversedBy").isNotEmpty())
                .andExpect(jsonPath("$.lines[2].type").value("REVERSAL"))
                .andExpect(jsonPath("$.lines[2].reason").value("Erreur de saisie"))
                .andExpect(jsonPath("$.lines[2].originalEntryId").value(wrong));

        statement(a, c, "?from=2026-12-05T00:00:00Z&to=2026-12-07T23:59:59Z")
                .andExpect(jsonPath("$.openingBalance").value("75.000"))
                .andExpect(jsonPath("$.totals.credits").value("40.000"))
                .andExpect(jsonPath("$.totals.payments").value("0.000"))
                .andExpect(jsonPath("$.totals.corrections").value("40.000"))
                .andExpect(jsonPath("$.closingBalance").value("75.000"))
                .andExpect(jsonPath("$.currentBalance").value("55.000"))
                .andExpect(jsonPath("$.lines.length()").value(2));

        statement(a, c, "?from=2026-12-09T00:00:00Z&to=2026-12-01T00:00:00Z")
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("INVALID_PERIOD"));
    }

    @Test
    void receiptAndTenantIsolation() throws Exception {
        Account a = merchant(), b = merchant();
        String c = customer(a, "Ahmed");
        op(a, c, "credits", "75.000", "2026-12-01T09:00:00Z", null);
        String pay = op(a, c, "payments", "20.000", "2026-12-08T09:00:00Z", null);
        call(a, get("/api/v1/ledger/" + pay + "/receipt"), null).andExpect(status().isOk())
                .andExpect(jsonPath("$.customerName").value("Ahmed"))
                .andExpect(jsonPath("$.entry.type").value("PAYMENT"))
                .andExpect(jsonPath("$.entry.amount").value("20.000"))
                .andExpect(jsonPath("$.entry.balance").value("55.000"))
                .andExpect(jsonPath("$.customerBalance").value("55.000"));
        call(b, get("/api/v1/ledger/" + pay + "/receipt"), null).andExpect(status().isNotFound());
        statement(b, c, "").andExpect(status().isNotFound());
    }
}
