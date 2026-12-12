package tn.karneti.customer;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.HashMap;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import tn.karneti.support.ApiTestSupport;

class CustomerApiTest extends ApiTestSupport {

    @Autowired JdbcTemplate jdbc;

    String create(Account a, String name) throws Exception {
        String id = UUID.randomUUID().toString();
        call(a, post("/api/v1/customers"), Map.of("id", id, "name", name)).andExpect(status().isCreated());
        return id;
    }

    @Test
    void nameAloneWorksWithZeroAccountAndDuplicatesAllowed() throws Exception {
        Account a = merchant();
        String id = UUID.randomUUID().toString();
        call(a, post("/api/v1/customers"), Map.of("id", id, "name", "  Ahmed "))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.name").value("Ahmed"))
                .andExpect(jsonPath("$.phone").isEmpty())
                .andExpect(jsonPath("$.balance").value("0.000"))
                .andExpect(jsonPath("$.version").value(0));
        create(a, "Ahmed");
        assertThat(read(call(a, get("/api/v1/customers"), null)).get("items").size()).isEqualTo(2);
        call(a, post("/api/v1/customers"), Map.of("id", UUID.randomUUID().toString(), "name", "  "))
                .andExpect(status().isBadRequest());
        call(a, post("/api/v1/customers"), Map.of("id", UUID.randomUUID().toString(), "name", "X", "phone", "abc"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void sameUuidIsIdempotentOtherPayloadConflicts() throws Exception {
        Account a = merchant();
        String id = UUID.randomUUID().toString();
        var body = Map.of("id", id, "name", "Amira", "phone", "20 123 456");
        call(a, post("/api/v1/customers"), body).andExpect(status().isCreated());
        call(a, post("/api/v1/customers"), body).andExpect(status().isCreated()).andExpect(jsonPath("$.id").value(id));
        call(a, post("/api/v1/customers"), Map.of("id", id, "name", "Autre"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("IDEMPOTENCY_CONFLICT"));
        assertThat(jdbc.queryForObject("select count(*) from customer_accounts where customer_id = ?::uuid", Integer.class, id))
                .isEqualTo(1);
    }

    @Test
    void otherTenantIsInvisible() throws Exception {
        Account a = merchant(), b = merchant();
        String id = create(a, "Salah");
        call(b, get("/api/v1/customers/" + id), null).andExpect(status().isNotFound());
        call(b, patch("/api/v1/customers/" + id), Map.of("version", 0, "name", "X")).andExpect(status().isNotFound());
        assertThat(read(call(b, get("/api/v1/customers").param("q", "salah"), null)).get("items").size()).isZero();
        // Reusing another tenant's UUID never reveals or touches it.
        call(b, post("/api/v1/customers"), Map.of("id", id, "name", "Salah")).andExpect(status().isConflict());
    }

    @Test
    void searchFoldsAccentsArabicArabiziAndPhone() throws Exception {
        Account a = merchant();
        create(a, "Mohamed");
        create(a, "محمد");
        create(a, "Éloïse");
        call(a, post("/api/v1/customers"), Map.of("id", UUID.randomUUID().toString(), "name", "Amira", "phone", "98 765 432"));
        assertThat(read(call(a, get("/api/v1/customers").param("q", "mo7amed"), null)).get("items").size()).isEqualTo(2);
        assertThat(read(call(a, get("/api/v1/customers").param("q", "محمد"), null)).get("items").size()).isEqualTo(2);
        assertThat(read(call(a, get("/api/v1/customers").param("q", "eloise"), null)).get("items").get(0).get("name").asString())
                .isEqualTo("Éloïse");
        assertThat(read(call(a, get("/api/v1/customers").param("q", "98765"), null)).get("items").get(0).get("name").asString())
                .isEqualTo("Amira");
        assertThat(read(call(a, get("/api/v1/customers").param("q", "zzzq"), null)).get("items").size()).isZero();
    }

    @Test
    void cursorPaginationCoversEveryCustomerOnce() throws Exception {
        Account a = merchant();
        for (int i = 0; i < 7; i++) create(a, "Client " + i);
        var seen = new java.util.HashSet<String>();
        String cursor = null;
        int pages = 0;
        do {
            var req = get("/api/v1/customers").param("limit", "3");
            if (cursor != null) req.param("cursor", cursor);
            var page = read(call(a, req, null));
            page.get("items").forEach(n -> seen.add(n.get("id").asString()));
            cursor = page.get("nextCursor").isNull() ? null : page.get("nextCursor").asString();
            pages++;
        } while (cursor != null);
        assertThat(seen).hasSize(7);
        assertThat(pages).isEqualTo(3);
        call(a, get("/api/v1/customers").param("cursor", "garbage!"), null).andExpect(status().isBadRequest());
    }

    @Test
    void patchUsesOptimisticLockAndArchiveNeedsZeroBalance() throws Exception {
        Account a = merchant();
        String id = create(a, "Ahmed");
        call(a, patch("/api/v1/customers/" + id), Map.of("version", 0, "phone", "20123456"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.version").value(1))
                .andExpect(jsonPath("$.name").value("Ahmed"));
        call(a, patch("/api/v1/customers/" + id), Map.of("version", 0, "name", "Stale"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("VERSION_CONFLICT"));
        var clearPhone = new HashMap<String, Object>();
        clearPhone.put("version", 1);
        clearPhone.put("phone", null);
        call(a, patch("/api/v1/customers/" + id), clearPhone).andExpect(jsonPath("$.phone").isEmpty());

        jdbc.update("update customer_accounts set balance = 5 where customer_id = ?::uuid", id);
        call(a, patch("/api/v1/customers/" + id), Map.of("version", 2, "archived", true))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("CUSTOMER_HAS_BALANCE"));
        jdbc.update("update customer_accounts set balance = 0 where customer_id = ?::uuid", id);
        call(a, patch("/api/v1/customers/" + id), Map.of("version", 2, "archived", true))
                .andExpect(status().isOk()).andExpect(jsonPath("$.archived").value(true));
        assertThat(read(call(a, get("/api/v1/customers"), null)).get("items").size()).isZero();
        // Archived, not deleted.
        call(a, get("/api/v1/customers/" + id), null).andExpect(status().isOk());
    }
}
