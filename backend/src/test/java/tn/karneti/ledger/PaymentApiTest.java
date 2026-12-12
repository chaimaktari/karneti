package tn.karneti.ledger;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.ResultActions;
import tn.karneti.common.ApiException;
import tn.karneti.common.Money;
import tn.karneti.support.ApiTestSupport;

class PaymentApiTest extends ApiTestSupport {

    @Autowired JdbcTemplate jdbc;
    @Autowired LedgerService ledger;

    static final String AT = "2026-12-11T09:41:00Z";

    String customer(Account a) throws Exception {
        String id = UUID.randomUUID().toString();
        call(a, post("/api/v1/customers"), Map.of("id", id, "name", "Client")).andExpect(status().isCreated());
        return id;
    }

    ResultActions op(Account a, String customer, String kind, String amount) throws Exception {
        return call(a, post("/api/v1/customers/" + customer + "/" + kind),
                Map.of("operationId", UUID.randomUUID().toString(), "amount", amount, "occurredAt", AT));
    }

    String entryId(ResultActions r) throws Exception {
        return read(r).get("entry").get("id").asString();
    }

    ResultActions reverse(Account a, String entry, String op, String reason) throws Exception {
        var body = new HashMap<String, Object>(Map.of("operationId", op, "occurredAt", AT));
        if (reason != null) body.put("reason", reason);
        return call(a, post("/api/v1/entries/" + entry + "/reversal"), body);
    }

    @Test
    void partialAndFullPayment() throws Exception {
        Account a = merchant();
        String c = customer(a);
        op(a, c, "credits", "75.000");
        op(a, c, "payments", "20.000").andExpect(status().isCreated())
                .andExpect(jsonPath("$.balance").value("55.000"))
                .andExpect(jsonPath("$.entry.type").value("PAYMENT"))
                .andExpect(jsonPath("$.entry.balanceAfter").value("55.000"));
        op(a, c, "payments", "55.001").andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("PAYMENT_EXCEEDS_BALANCE"))
                .andExpect(jsonPath("$.maxAllowed").value("55.000"));
        op(a, c, "payments", "55.000").andExpect(jsonPath("$.balance").value("0.000"));
        op(a, c, "payments", "0.001").andExpect(status().isConflict());
        op(a, c, "payments", "0.000").andExpect(status().isBadRequest());
    }

    @Test
    void paymentUnblocksACustomerAboveTheLimit() throws Exception {
        Account a = merchant();
        String c = customer(a);
        op(a, c, "credits", "105.000");
        long version = read(call(a, get("/api/v1/business/settings"), null)).get("version").asLong();
        call(a, patch("/api/v1/business/settings"), Map.of("version", version, "limitEnabled", true, "limitAmount", "100.000"));
        op(a, c, "credits", "1.000").andExpect(status().isConflict());
        // Payments stay allowed while blocked.
        op(a, c, "payments", "6.000").andExpect(status().isCreated())
                .andExpect(jsonPath("$.balance").value("99.000"))
                .andExpect(jsonPath("$.limit.reached").value(false))
                .andExpect(jsonPath("$.limit.alert").value(true));
        op(a, c, "credits", "1.000").andExpect(status().isCreated()).andExpect(jsonPath("$.balance").value("100.000"));
    }

    @Test
    void reversalIsAuditedUniqueAndNeverNegative() throws Exception {
        Account a = merchant();
        String c = customer(a);
        String credit = entryId(op(a, c, "credits", "20.000"));
        reverse(a, credit, UUID.randomUUID().toString(), null).andExpect(status().isBadRequest());
        reverse(a, credit, UUID.randomUUID().toString(), " ").andExpect(status().isBadRequest());

        String op = UUID.randomUUID().toString();
        reverse(a, credit, op, "Erreur de saisie").andExpect(status().isCreated())
                .andExpect(jsonPath("$.balance").value("0.000"))
                .andExpect(jsonPath("$.entry.type").value("REVERSAL"))
                .andExpect(jsonPath("$.entry.amount").value("20.000"))
                .andExpect(jsonPath("$.entry.originalEntryId").value(credit))
                .andExpect(jsonPath("$.entry.reason").value("Erreur de saisie"));
        // Replay returns the same result; a second correction is refused.
        reverse(a, credit, op, "Erreur de saisie").andExpect(status().isCreated());
        reverse(a, credit, UUID.randomUUID().toString(), "Encore").andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("ALREADY_REVERSED"));
        call(a, get("/api/v1/entries/" + credit), null).andExpect(jsonPath("$.reversedBy").isNotEmpty());
        assertThat(jdbc.queryForObject("select count(*) from audit_events where action = 'LEDGER_REVERSAL' and target_id in "
                + "(select id from ledger_entries where original_entry_id = ?::uuid)", Long.class, credit)).isEqualTo(1);

        // Payments and reversals cannot be reversed; a reversal that would go negative is refused.
        String c2 = customer(a);
        String big = entryId(op(a, c2, "credits", "20.000"));
        String pay = entryId(op(a, c2, "payments", "15.000"));
        reverse(a, pay, UUID.randomUUID().toString(), "x").andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("NOT_REVERSIBLE"));
        reverse(a, big, UUID.randomUUID().toString(), "x").andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("REVERSAL_EXCEEDS_BALANCE"));
    }

    @Test
    void historyIsStableNewestFirstAndPaged() throws Exception {
        Account a = merchant();
        String c = customer(a);
        for (int i = 1; i <= 5; i++) op(a, c, "credits", i + ".000");
        op(a, c, "payments", "2.000");
        var seen = new ArrayList<String>();
        String cursor = null;
        do {
            var page = read(call(a, get("/api/v1/customers/" + c + "/entries?limit=4" + (cursor == null ? "" : "&cursor=" + cursor)), null));
            page.get("items").forEach(e -> seen.add(e.get("type").asString() + ":" + e.get("amount").asString()
                    + ":" + e.get("balanceAfter").asString()));
            cursor = page.get("nextCursor").isNull() ? null : page.get("nextCursor").asString();
        } while (cursor != null);
        assertThat(seen).containsExactly("PAYMENT:2.000:13.000", "CREDIT:5.000:15.000", "CREDIT:4.000:10.000",
                "CREDIT:3.000:6.000", "CREDIT:2.000:3.000", "CREDIT:1.000:1.000");
        var first = read(call(a, get("/api/v1/customers/" + c + "/entries"), null)).get("items").get(0);
        assertThat(first.get("occurredAt").asString()).isEqualTo("2026-12-11T09:41:00Z");
        assertThat(first.get("recordedAt").asString()).isNotEqualTo(first.get("occurredAt").asString());
        call(a, get("/api/v1/customers/" + c + "/entries?cursor=abc"), null).andExpect(status().isBadRequest());
    }

    @Test
    void otherTenantSeesNothing() throws Exception {
        Account a = merchant();
        Account b = merchant();
        String c = customer(a);
        String credit = entryId(op(a, c, "credits", "10.000"));
        call(b, get("/api/v1/customers/" + c + "/entries"), null).andExpect(status().isNotFound());
        call(b, get("/api/v1/entries/" + credit), null).andExpect(status().isNotFound());
        op(b, c, "payments", "1.000").andExpect(status().isNotFound());
        reverse(b, credit, UUID.randomUUID().toString(), "x").andExpect(status().isNotFound());
        call(a, get("/api/v1/customers/" + c), null).andExpect(jsonPath("$.balance").value("10.000"));
    }

    @Test
    void concurrentPaymentsCreditsAndReversalsStayConsistent() throws Exception {
        Account a = merchant();
        String c = customer(a);
        UUID business = UUID.fromString(a.businessId()), user = UUID.fromString(a.userId());
        UUID customer = UUID.fromString(c);
        String credit = entryId(op(a, c, "credits", "50.000"));
        Instant at = Instant.parse(AT);

        var tasks = new ArrayList<Callable<String>>();
        CountDownLatch go = new CountDownLatch(1);
        for (int i = 0; i < 6; i++) {
            boolean pay = i % 2 == 0;
            tasks.add(() -> {
                go.await();
                try {
                    if (pay) ledger.payment(business, user, customer, UUID.randomUUID(), new Money(new BigDecimal("20.000")), null, at, "d");
                    else ledger.credit(business, user, customer, UUID.randomUUID(), new Money(new BigDecimal("5.000")), null, at, "d");
                    return pay ? "pay" : "credit";
                } catch (ApiException e) {
                    return e.code();
                }
            });
        }
        for (int i = 0; i < 3; i++) {
            tasks.add(() -> {
                go.await();
                try {
                    ledger.reverse(business, user, UUID.fromString(credit), UUID.randomUUID(), "Erreur", at, "d");
                    return "reversal";
                } catch (ApiException e) {
                    return e.code();
                }
            });
        }
        var pool = Executors.newFixedThreadPool(tasks.size());
        var futures = new ArrayList<Future<String>>();
        for (var t : tasks) futures.add(pool.submit(t));
        go.countDown();
        var results = new ArrayList<String>();
        for (var f : futures) results.add(f.get());
        pool.shutdown();

        assertThat(results.stream().filter("reversal"::equals).count()).isLessThanOrEqualTo(1);
        BigDecimal balance = jdbc.queryForObject("select balance from customer_accounts where customer_id = ?::uuid", BigDecimal.class, c);
        BigDecimal sum = jdbc.queryForObject("select coalesce(sum(delta), 0) from ledger_entries where customer_id = ?::uuid", BigDecimal.class, c);
        assertThat(balance).isEqualByComparingTo(sum);
        assertThat(balance.signum()).isGreaterThanOrEqualTo(0);
        BigDecimal lastAfter = jdbc.queryForObject("select balance_after from ledger_entries where customer_id = ?::uuid order by seq desc limit 1",
                BigDecimal.class, c);
        assertThat(lastAfter).isEqualByComparingTo(balance);
    }
}
