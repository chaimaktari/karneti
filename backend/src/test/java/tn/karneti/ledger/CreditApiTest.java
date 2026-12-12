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

class CreditApiTest extends ApiTestSupport {

    @Autowired JdbcTemplate jdbc;
    @Autowired LedgerService ledger;

    String customer(Account a) throws Exception {
        String id = UUID.randomUUID().toString();
        call(a, post("/api/v1/customers"), Map.of("id", id, "name", "Client")).andExpect(status().isCreated());
        return id;
    }

    ResultActions credit(Account a, String customer, String amount) throws Exception {
        return credit(a, customer, amount, UUID.randomUUID().toString(), null);
    }

    ResultActions credit(Account a, String customer, String amount, String op, String note) throws Exception {
        var body = new java.util.HashMap<String, Object>(Map.of("operationId", op, "amount", amount,
                "occurredAt", "2026-12-11T09:41:00Z"));
        if (note != null) body.put("note", note);
        return call(a, post("/api/v1/customers/" + customer + "/credits"), body);
    }

    void enableLimit(Account a, String limit) throws Exception {
        long version = read(call(a, get("/api/v1/business/settings"), null)).get("version").asLong();
        call(a, patch("/api/v1/business/settings"), Map.of("version", version, "limitEnabled", true, "limitAmount", limit))
                .andExpect(status().isOk()).andExpect(jsonPath("$.limitEnabled").value(true));
    }

    @Test
    void creditAddsExactlyWithoutLimit() throws Exception {
        Account a = merchant();
        String c = customer(a);
        credit(a, c, "75.000").andExpect(status().isCreated());
        credit(a, c, "20.000", UUID.randomUUID().toString(), "2 kg de tomates, 3 pains")
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.balance").value("95.000"))
                .andExpect(jsonPath("$.entry.type").value("CREDIT"))
                .andExpect(jsonPath("$.entry.amount").value("20.000"))
                .andExpect(jsonPath("$.entry.balanceAfter").value("95.000"))
                .andExpect(jsonPath("$.entry.note").value("2 kg de tomates, 3 pains"))
                .andExpect(jsonPath("$.limit.enabled").value(false));
        // No limit by default: large amounts pass.
        credit(a, c, "5000.000").andExpect(status().isCreated());
    }

    @Test
    void limitBoundariesFromTheDesignBook() throws Exception {
        Account a = merchant();
        enableLimit(a, "100.000");
        String c = customer(a);
        credit(a, c, "89.000").andExpect(jsonPath("$.limit.alert").value(false));
        String c2 = customer(a);
        credit(a, c2, "90.000").andExpect(jsonPath("$.limit.alert").value(true)).andExpect(jsonPath("$.limit.reached").value(false));

        String m = customer(a);
        credit(a, m, "99.500").andExpect(status().isCreated()).andExpect(jsonPath("$.limit.alert").value(true));
        credit(a, m, "4.500").andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("CREDIT_LIMIT_EXCEEDED"))
                .andExpect(jsonPath("$.balance").value("99.500"))
                .andExpect(jsonPath("$.limit").value("100.000"))
                .andExpect(jsonPath("$.maxAllowed").value("0.500"));
        credit(a, m, "5.500").andExpect(status().isConflict()).andExpect(jsonPath("$.maxAllowed").value("0.500"));
        credit(a, m, "0.500").andExpect(status().isCreated())
                .andExpect(jsonPath("$.balance").value("100.000")).andExpect(jsonPath("$.limit.reached").value(true));
        credit(a, m, "0.001").andExpect(status().isConflict()).andExpect(jsonPath("$.maxAllowed").value("0.000"));
    }

    @Test
    void existingBalanceAboveLoweredLimitIsKeptButBlocked() throws Exception {
        Account a = merchant();
        String s = customer(a);
        credit(a, s, "105.000").andExpect(status().isCreated());
        enableLimit(a, "100.000");
        call(a, get("/api/v1/customers/" + s), null).andExpect(jsonPath("$.balance").value("105.000"));
        credit(a, s, "1.000").andExpect(status().isConflict()).andExpect(jsonPath("$.maxAllowed").value("0.000"));
        // Disabling the limit unblocks.
        long v = read(call(a, get("/api/v1/business/settings"), null)).get("version").asLong();
        call(a, patch("/api/v1/business/settings"), Map.of("version", v, "limitEnabled", false)).andExpect(status().isOk());
        credit(a, s, "1.000").andExpect(status().isCreated()).andExpect(jsonPath("$.balance").value("106.000"));
    }

    @Test
    void settingsUseOptimisticLockAndRejectZeroLimit() throws Exception {
        Account a = merchant();
        long v = read(call(a, get("/api/v1/business/settings"), null)).get("version").asLong();
        call(a, patch("/api/v1/business/settings"), Map.of("version", v, "limitAmount", "0.000"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("INVALID_AMOUNT"));
        call(a, patch("/api/v1/business/settings"), Map.of("version", v, "limitAmount", "150.000")).andExpect(status().isOk());
        call(a, patch("/api/v1/business/settings"), Map.of("version", v, "limitAmount", "120.000"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("VERSION_CONFLICT"));
    }

    @Test
    void invalidAmountsRejected() throws Exception {
        Account a = merchant();
        String c = customer(a);
        credit(a, c, "0.000").andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("INVALID_AMOUNT"));
        credit(a, c, "20").andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("INVALID_AMOUNT"));
        credit(a, c, "1.0001").andExpect(status().isBadRequest());
        credit(a, c, "-5.000").andExpect(status().isBadRequest());
        call(a, post("/api/v1/customers/" + c + "/credits"),
                Map.of("operationId", UUID.randomUUID().toString(), "amount", 20.0, "occurredAt", "2026-12-11T09:41:00Z"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void replaySameUuidReturnsOriginalAndOtherPayloadConflicts() throws Exception {
        Account a = merchant();
        String c = customer(a);
        String op = UUID.randomUUID().toString();
        String first = read(credit(a, c, "20.000", op, "pain")).get("entry").get("id").asString();
        credit(a, c, "20.000", op, "pain").andExpect(status().isCreated())
                .andExpect(jsonPath("$.entry.id").value(first)).andExpect(jsonPath("$.balance").value("20.000"));
        credit(a, c, "21.000", op, "pain").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("IDEMPOTENCY_CONFLICT"));
        assertThat(jdbc.queryForObject("select count(*) from ledger_entries where customer_id = ?::uuid", Integer.class, c)).isEqualTo(1);
    }

    @Test
    void otherTenantCustomerIs404() throws Exception {
        Account a = merchant(), b = merchant();
        String c = customer(a);
        credit(b, c, "1.000").andExpect(status().isNotFound());
        call(a, get("/api/v1/customers/" + c), null).andExpect(jsonPath("$.balance").value("0.000"));
    }

    @Test
    void concurrentCreditsNeverExceedTheLimit() throws Exception {
        Account a = merchant();
        enableLimit(a, "100.000");
        UUID business = UUID.fromString(a.businessId()), user = UUID.fromString(a.userId());
        UUID c = UUID.fromString(customer(a));
        int n = 8;
        var pool = Executors.newFixedThreadPool(n);
        var start = new CountDownLatch(1);
        var futures = new ArrayList<Future<Boolean>>();
        for (int i = 0; i < n; i++) {
            Callable<Boolean> task = () -> {
                start.await();
                try {
                    ledger.credit(business, user, c, UUID.randomUUID(), Money.parse("30.000"), null, Instant.now(), "t");
                    return true;
                } catch (ApiException e) {
                    assertThat(e.code()).isEqualTo("CREDIT_LIMIT_EXCEEDED");
                    return false;
                }
            };
            futures.add(pool.submit(task));
        }
        start.countDown();
        int ok = 0;
        for (var f : futures) if (f.get()) ok++;
        pool.shutdown();
        assertThat(ok).isEqualTo(3);
        assertThat(jdbc.queryForObject("select balance from customer_accounts where customer_id = ?", BigDecimal.class, c))
                .isEqualByComparingTo("90.000");
        assertThat(jdbc.queryForObject("select sum(delta) from ledger_entries where customer_id = ?", BigDecimal.class, c))
                .isEqualByComparingTo("90.000");
    }

    @Test
    void concurrentReplayOfSameUuidWritesOnce() throws Exception {
        Account a = merchant();
        UUID business = UUID.fromString(a.businessId()), user = UUID.fromString(a.userId());
        UUID c = UUID.fromString(customer(a));
        UUID op = UUID.randomUUID();
        Instant at = Instant.parse("2026-12-11T09:41:00Z");
        var pool = Executors.newFixedThreadPool(4);
        var start = new CountDownLatch(1);
        var futures = new ArrayList<Future<UUID>>();
        for (int i = 0; i < 4; i++) {
            futures.add(pool.submit(() -> {
                start.await();
                return ledger.credit(business, user, c, op, Money.parse("10.000"), null, at, "t").entry().id();
            }));
        }
        start.countDown();
        var ids = new java.util.HashSet<UUID>();
        for (var f : futures) ids.add(f.get());
        pool.shutdown();
        assertThat(ids).hasSize(1);
        assertThat(jdbc.queryForObject("select balance from customer_accounts where customer_id = ?", BigDecimal.class, c))
                .isEqualByComparingTo("10.000");
    }
}
