package tn.karneti;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import io.micrometer.core.instrument.MeterRegistry;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.ClassPathResource;
import org.springframework.jdbc.core.JdbcTemplate;
import tn.karneti.support.ApiTestSupport;

/** P17: injection, post-restore invariants, metrics without content. */
class ReliabilityTest extends ApiTestSupport {

    @Autowired JdbcTemplate jdbc;
    @Autowired MeterRegistry metrics;

    @Test
    void sqlAndLikeMetacharactersAreData() throws Exception {
        Account a = merchant();
        String evil = "x'); drop table ledger_entries; --";
        String id = UUID.randomUUID().toString();
        call(a, post("/api/v1/customers"), Map.of("id", id, "name", evil)).andExpect(status().isCreated())
                .andExpect(jsonPath("$.name").value(evil));
        call(a, post("/api/v1/customers"), Map.of("id", UUID.randomUUID().toString(), "name", "Ahmed"))
                .andExpect(status().isCreated());
        var injected = read(call(a, get("/api/v1/customers").param("q", "' or '1'='1"), null)
                .andExpect(status().isOk())).get("items");
        injected.forEach(c -> assertThat(c.get("name").asString()).isNotEqualTo("Ahmed"));
        // LIKE wildcards: SearchNormalizer folds punctuation away and the remaining text is escaped (CustomerService.like).
        assertThat(jdbc.queryForObject("select count(*) from ledger_entries", Long.class)).isNotNull();
        // Path injection on ids is a 400, never a query.
        call(a, get("/api/v1/customers/1 or 1=1"), null).andExpect(status().isBadRequest());
    }

    @Test
    void ledgerInvariantsHoldAfterRealActivity() throws Exception {
        Account a = merchant();
        String c = UUID.randomUUID().toString();
        call(a, post("/api/v1/customers"), Map.of("id", c, "name", "Ahmed")).andExpect(status().isCreated());
        for (String[] op : new String[][] {{"credits", "75.000"}, {"credits", "20.000"}, {"payments", "20.000"}}) {
            call(a, post("/api/v1/customers/" + c + "/" + op[0]), Map.of("operationId", UUID.randomUUID().toString(),
                    "amount", op[1], "occurredAt", "2026-12-11T09:41:00Z")).andExpect(status().isCreated());
        }
        String sql = new ClassPathResource("db/verify/ledger_invariants.sql").getContentAsString(StandardCharsets.UTF_8);
        assertThat(jdbc.queryForList(sql)).isEmpty();
    }

    @Test
    void syncMetricsCountOutcomesWithoutContent() throws Exception {
        Account a = merchant();
        double before = metrics.find("karneti.sync.operations").tag("status", "REJECTED").counters().stream()
                .mapToDouble(m -> m.count()).sum();
        call(a, post("/api/v1/sync/push"), Map.of("operations", List.of(Map.of("opId", UUID.randomUUID().toString(),
                "kind", "PAYMENT", "customerId", UUID.randomUUID().toString(), "amount", "1.000"))))
                .andExpect(status().isOk());
        var rejected = metrics.find("karneti.sync.operations").tag("status", "REJECTED").counters();
        assertThat(rejected.stream().mapToDouble(m -> m.count()).sum()).isEqualTo(before + 1);
        rejected.forEach(m -> m.getId().getTags().forEach(t ->
                assertThat(t.getValue()).doesNotContain(a.businessId()).doesNotContain("1.000")));
    }
}
