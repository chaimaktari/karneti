package tn.karneti.sync;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockMultipartFile;
import tn.karneti.support.ApiTestSupport;
import tools.jackson.databind.JsonNode;

class SyncApiTest extends ApiTestSupport {

    @Autowired JdbcTemplate jdbc;

    static Map<String, Object> customerOp(String id, String name) {
        return Map.of("opId", id, "kind", "CUSTOMER", "customerId", id, "name", name);
    }

    static Map<String, Object> money(String kind, String customer, String amount) {
        return money(kind, customer, amount, UUID.randomUUID().toString());
    }

    static Map<String, Object> money(String kind, String customer, String amount, String op) {
        return Map.of("opId", op, "kind", kind, "customerId", customer, "amount", amount,
                "occurredAt", "2026-12-11T09:41:00Z");
    }

    JsonNode push(Account a, Object... ops) throws Exception {
        return read(call(a, post("/api/v1/sync/push").header("X-Device-Id", "dev"), Map.of("operations", List.of(ops)))
                .andExpect(status().isOk())).get("results");
    }

    JsonNode pull(Account a, String cursor, int limit) throws Exception {
        var req = get("/api/v1/sync/pull").param("limit", Integer.toString(limit));
        if (cursor != null) req.param("cursor", cursor);
        return read(call(a, req, null).andExpect(status().isOk()));
    }

    String customerAt95(Account a) throws Exception {
        String c = UUID.randomUUID().toString();
        JsonNode r = push(a, customerOp(c, "Ahmed"), money("CREDIT", c, "95.000"));
        assertThat(r.get(1).get("status").asString()).isEqualTo("APPLIED");
        return c;
    }

    void limit100(Account a) throws Exception {
        long v = read(call(a, get("/api/v1/business/settings"), null)).get("version").asLong();
        call(a, patch("/api/v1/business/settings"), Map.of("version", v, "limitEnabled", true, "limitAmount", "100.000"))
                .andExpect(status().isOk());
    }

    @Test
    void twoDevicesAt95AddFourEachOneAcceptedOneRejected() throws Exception {
        Account a = merchant();
        limit100(a);
        String c = customerAt95(a);
        var pool = Executors.newFixedThreadPool(2);
        var start = new CountDownLatch(1);
        Callable<JsonNode> device = () -> {
            start.await();
            return push(a, money("CREDIT", c, "4.000")).get(0);
        };
        var f1 = pool.submit(device);
        var f2 = pool.submit(device);
        start.countDown();
        List<String> outcomes = new ArrayList<>(List.of(f1.get().get("status").asString(), f2.get().get("status").asString()));
        pool.shutdown();
        assertThat(outcomes).containsExactlyInAnyOrder("APPLIED", "REJECTED");
        JsonNode rejected = f1.get().get("status").asString().equals("REJECTED") ? f1.get() : f2.get();
        assertThat(rejected.get("code").asString()).isEqualTo("CREDIT_LIMIT_EXCEEDED");
        assertThat(balance(a, c)).isEqualTo("99.000");
    }

    @Test
    void retryAfterCommitAndCrashBeforeAckUseTheSameUuidOnce() throws Exception {
        Account a = merchant();
        String c = customerAt95(a);
        String op = UUID.randomUUID().toString();
        JsonNode first = push(a, money("PAYMENT", c, "20.000", op)).get(0);
        // The ack was lost: the device sends the whole batch again.
        JsonNode again = push(a, money("PAYMENT", c, "20.000", op)).get(0);
        assertThat(again.get("status").asString()).isEqualTo("APPLIED");
        assertThat(again.get("entry").get("id").asString()).isEqualTo(first.get("entry").get("id").asString());
        assertThat(balance(a, c)).isEqualTo("75.000");
        // Same UUID with another amount is not a retry.
        JsonNode other = push(a, money("PAYMENT", c, "21.000", op)).get(0);
        assertThat(other.get("status").asString()).isEqualTo("REJECTED");
        assertThat(other.get("code").asString()).isEqualTo("IDEMPOTENCY_CONFLICT");
    }

    @Test
    void customerBeforeCreditAndRefusedCustomerRefusesItsOperations() throws Exception {
        Account a = merchant();
        String ok = UUID.randomUUID().toString();
        String bad = UUID.randomUUID().toString();
        JsonNode r = push(a,
                customerOp(ok, "Hamza"), money("CREDIT", ok, "12.000"),
                customerOp(bad, " "), money("CREDIT", bad, "5.000"),
                money("PAYMENT", ok, "2.000"));
        List<String> s = new ArrayList<>();
        r.forEach(x -> s.add(x.get("status").asString() + ":" + (x.get("code").isNull() ? "" : x.get("code").asString())));
        assertThat(s).containsExactly("APPLIED:", "APPLIED:", "REJECTED:VALIDATION_FAILED",
                "REJECTED:CUSTOMER_REJECTED", "APPLIED:");
        assertThat(balance(a, ok)).isEqualTo("10.000");
        // A credit sent before its customer exists is refused, nothing is half-applied.
        String later = UUID.randomUUID().toString();
        assertThat(push(a, money("CREDIT", later, "1.000")).get(0).get("code").asString()).isEqualTo("NOT_FOUND");
    }

    @Test
    void bootstrapThenPullSeesOtherDeviceChangesWithoutGaps() throws Exception {
        Account a = merchant();
        String c = customerAt95(a);
        JsonNode snap = read(call(a, post("/api/v1/sync/bootstrap"), null).andExpect(status().isOk()));
        assertThat(snap.get("customers").get(0).get("balance").asString()).isEqualTo("95.000");
        String cursor = snap.get("cursor").asString();
        assertThat(pull(a, cursor, 10).get("items")).isEmpty();

        // Device B writes in parallel while device A pages through with limit 1.
        var pool = Executors.newFixedThreadPool(4);
        List<java.util.concurrent.Future<?>> writes = new ArrayList<>();
        for (int i = 0; i < 8; i++) writes.add(pool.submit(() -> push(a, money("CREDIT", c, "1.000"))));
        Set<String> entries = new HashSet<>();
        String balance = null;
        boolean done = false;
        while (!done) {
            JsonNode page = pull(a, cursor, 1);
            for (JsonNode ch : page.get("items")) {
                if (ch.get("entity").asString().equals("LEDGER")) entries.add(ch.get("id").asString());
                if (ch.get("entity").asString().equals("CUSTOMER")) balance = ch.get("customer").get("balance").asString();
            }
            cursor = page.get("cursor").asString();
            done = !page.get("hasMore").asBoolean() && writes.stream().allMatch(java.util.concurrent.Future::isDone);
        }
        pool.shutdown();
        for (var w : writes) w.get();
        assertThat(entries).hasSize(8);
        assertThat(balance).isEqualTo("103.000");
    }

    @Test
    void staleSettingsArePulledAndInvalidCursorRefused() throws Exception {
        Account a = merchant();
        String cursor = read(call(a, post("/api/v1/sync/bootstrap"), null)).get("cursor").asString();
        limit100(a); // done on another device
        JsonNode items = pull(a, cursor, 50).get("items");
        assertThat(items.get(0).get("entity").asString()).isEqualTo("SETTINGS");
        assertThat(items.get(0).get("settings").get("limitEnabled").asBoolean()).isTrue();
        assertThat(items.get(0).get("settings").get("limitAmount").asString()).isEqualTo("100.000");
        call(a, get("/api/v1/sync/pull").param("cursor", "not-a-cursor"), null).andExpect(status().isBadRequest());
    }

    @Test
    void anotherTenantSeesAndTouchesNothing() throws Exception {
        Account a = merchant();
        Account b = merchant();
        String c = customerAt95(a);
        assertThat(pull(b, null, 100).get("items")).isEmpty();
        JsonNode r = push(b, money("PAYMENT", c, "5.000")).get(0);
        assertThat(r.get("status").asString()).isEqualTo("REJECTED");
        assertThat(r.get("code").asString()).isEqualTo("NOT_FOUND");
        assertThat(balance(a, c)).isEqualTo("95.000");
    }

    @Test
    void concurrentPaymentsNeverGoBelowZero() throws Exception {
        Account a = merchant();
        String c = customerAt95(a);
        var pool = Executors.newFixedThreadPool(2);
        var start = new CountDownLatch(1);
        Callable<String> device = () -> {
            start.await();
            return push(a, money("PAYMENT", c, "60.000")).get(0).get("status").asString();
        };
        var f1 = pool.submit(device);
        var f2 = pool.submit(device);
        start.countDown();
        assertThat(List.of(f1.get(), f2.get())).containsExactlyInAnyOrder("APPLIED", "REJECTED");
        pool.shutdown();
        assertThat(balance(a, c)).isEqualTo("35.000");
    }

    @Test
    void voiceRecordedOfflineIsLinkedToItsCreditAfterwards() throws Exception {
        Account a = merchant();
        call(a, post("/api/v1/onboarding"), Map.of("trade", "GROCERY", "language", "fr")).andExpect(status().isOk());
        String c = UUID.randomUUID().toString();
        String creditOp = UUID.randomUUID().toString();
        push(a, customerOp(c, "Ahmed"), money("CREDIT", c, "20.000", creditOp));
        String clientVoice = UUID.randomUUID().toString();
        mvc.perform(multipart("/api/v1/voice-notes")
                        .file(new MockMultipartFile("audio", "n.wav", "audio/wav", wav()))
                        .param("clientVoiceId", clientVoice).param("consent", "true").param("durationMs", "3000")
                        .header("Authorization", "Bearer " + a.token()))
                .andExpect(status().isAccepted());
        var link = new HashMap<String, Object>(Map.of("opId", UUID.randomUUID().toString(), "kind", "VOICE",
                "clientVoiceId", clientVoice, "entryOperationId", creditOp));
        assertThat(push(a, link).get(0).get("status").asString()).isEqualTo("APPLIED");
        assertThat(push(a, link).get(0).get("status").asString()).isEqualTo("APPLIED"); // replay is harmless
        String amount = jdbc.queryForObject("""
                select e.amount::text from voice_notes v join ledger_entries e on e.id = v.ledger_entry_id
                where v.client_voice_id = ?::uuid""", String.class, clientVoice);
        assertThat(amount).isEqualTo("20.000"); // the voice never changes the amount
    }

    static byte[] wav() {
        byte[] b = new byte[64];
        System.arraycopy("RIFF".getBytes(), 0, b, 0, 4);
        System.arraycopy("WAVE".getBytes(), 0, b, 8, 4);
        return b;
    }

    String balance(Account a, String customer) throws Exception {
        return read(call(a, get("/api/v1/customers/" + customer), null)).get("balance").asString();
    }
}
