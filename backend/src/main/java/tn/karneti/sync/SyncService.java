package tn.karneti.sync;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Base64;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;
import tn.karneti.business.BusinessService;
import tn.karneti.common.ApiException;
import tn.karneti.common.Money;
import tn.karneti.customer.CustomerService;
import tn.karneti.customer.CustomerService.CustomerDto;
import tn.karneti.ledger.LedgerService;

/**
 * Multi-device sync. Writes go through the same ledger/customer services as the REST endpoints (same validation,
 * locks and idempotency), one transaction per operation: a business refusal rejects that operation only.
 */
@Service
public class SyncService {

    public enum Kind { CUSTOMER, CREDIT, PAYMENT, VOICE }

    public enum Outcome { APPLIED, REJECTED, RETRY }

    public record Op(UUID opId, Kind kind, UUID customerId, Money amount, String note, UUID voiceId, String name,
                     String phone, Instant occurredAt, UUID clientVoiceId, UUID entryOperationId) {}

    public record OpResult(UUID opId, Outcome status, String code, String message, LedgerService.Entry entry,
                           Money balance, CustomerDto customer) {
        static OpResult of(UUID op, Outcome s, String code, String message) {
            return new OpResult(op, s, code, message, null, null, null);
        }
    }

    public record Snapshot(List<CustomerDto> customers, BusinessService.Profile settings, String cursor) {}

    public record Change(String entity, UUID id, CustomerDto customer, LedgerService.Entry entry,
                         BusinessService.Profile settings) {}

    public record Changes(List<Change> items, String cursor, boolean hasMore) {}

    private final JdbcClient db;
    private final CustomerService customers;
    private final LedgerService ledger;
    private final BusinessService business;
    /** Outcome counts per kind/code; no ids, amounts or tenant. */
    private final io.micrometer.core.instrument.MeterRegistry metrics;

    public SyncService(JdbcClient db, CustomerService customers, LedgerService ledger, BusinessService business,
                       io.micrometer.core.instrument.MeterRegistry metrics) {
        this.metrics = metrics;
        this.db = db;
        this.customers = customers;
        this.ledger = ledger;
        this.business = business;
    }

    static String cursor(long seq) {
        return Base64.getUrlEncoder().withoutPadding().encodeToString(("s1:" + seq).getBytes(StandardCharsets.UTF_8));
    }

    static long seq(String cursor) {
        if (cursor == null || cursor.isBlank()) return 0;
        try {
            String raw = new String(Base64.getUrlDecoder().decode(cursor), StandardCharsets.UTF_8);
            if (!raw.startsWith("s1:")) throw new IllegalArgumentException();
            long v = Long.parseLong(raw.substring(3));
            if (v < 0) throw new IllegalArgumentException();
            return v;
        } catch (IllegalArgumentException e) {
            throw new ApiException(400, "INVALID_CURSOR", "Unknown sync cursor");
        }
    }

    private long head(UUID businessId) {
        return db.sql("select coalesce(max(seq), 0) from sync_changes where business_id = ?").param(businessId)
                .query(Long.class).single();
    }

    /** Full copy plus the cursor it is consistent with (one repeatable-read snapshot). */
    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    public Snapshot bootstrap(UUID businessId, UUID userId) {
        long cursor = head(businessId);
        List<CustomerDto> all = new ArrayList<>();
        String page = null;
        do {
            var p = customers.list(businessId, null, page, 100);
            all.addAll(p.items());
            page = p.nextCursor();
        } while (page != null);
        return new Snapshot(all, business.profile(businessId, userId), cursor(cursor));
    }

    /** Changes after the cursor, current state of each changed object (latest wins inside the page). */
    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    public Changes pull(UUID businessId, UUID userId, String cursor, int limit) {
        int size = Math.max(1, Math.min(limit, 500));
        record Row(long seq, String entity, UUID entityId) {}
        List<Row> rows = db.sql("""
                        select seq, entity, entity_id from sync_changes
                        where business_id = ? and seq > ? order by seq limit ?""")
                .params(businessId, seq(cursor), size + 1).query(Row.class).list();
        boolean more = rows.size() > size;
        if (more) rows = rows.subList(0, size);
        Map<String, Change> out = new LinkedHashMap<>();
        for (Row r : rows) {
            switch (r.entity()) {
                case "CUSTOMER" -> out.put("C" + r.entityId(),
                        new Change("CUSTOMER", r.entityId(), customers.get(businessId, r.entityId()), null, null));
                case "LEDGER" -> {
                    var e = ledger.get(businessId, r.entityId());
                    out.put("L" + e.id(), new Change("LEDGER", e.id(), null, e, null));
                    // The balance moved too.
                    out.remove("C" + e.customerId());
                    out.put("C" + e.customerId(),
                            new Change("CUSTOMER", e.customerId(), customers.get(businessId, e.customerId()), null, null));
                }
                case "SETTINGS" -> {
                    out.remove("S");
                    out.put("S", new Change("SETTINGS", businessId, null, null, business.profile(businessId, userId)));
                }
                default -> { } // VOICE/ACCOUNT: nothing the app keeps offline
            }
        }
        long last = rows.isEmpty() ? seq(cursor) : rows.getLast().seq();
        return new Changes(new ArrayList<>(out.values()), cursor(last), more);
    }

    /**
     * Applies operations in the order sent. Stops at the first transient failure (the rest is RETRY, order kept);
     * a refused customer refuses the operations that depend on it.
     */
    public List<OpResult> push(UUID businessId, UUID userId, String deviceId, List<Op> ops) {
        List<OpResult> results = new ArrayList<>();
        Set<UUID> refused = new HashSet<>();
        boolean stopped = false;
        for (Op op : ops) {
            if (stopped) {
                results.add(OpResult.of(op.opId(), Outcome.RETRY, "NOT_PROCESSED", "An earlier operation must go first"));
                continue;
            }
            if (op.customerId() != null && refused.contains(op.customerId())) {
                results.add(OpResult.of(op.opId(), Outcome.REJECTED, "CUSTOMER_REJECTED", "The customer was refused"));
                continue;
            }
            try {
                results.add(apply(businessId, userId, deviceId, op));
            } catch (ApiException e) {
                if (e.status() >= 500 || e.status() == 429) {
                    stopped = true;
                    results.add(OpResult.of(op.opId(), Outcome.RETRY, e.code(), e.getMessage()));
                } else {
                    if (op.kind() == Kind.CUSTOMER) refused.add(op.customerId());
                    results.add(OpResult.of(op.opId(), Outcome.REJECTED, e.code(), e.getMessage()));
                }
            } catch (RuntimeException e) {
                stopped = true;
                results.add(OpResult.of(op.opId(), Outcome.RETRY, "UNAVAILABLE", "Try again later"));
            }
        }
        for (int i = 0; i < results.size(); i++) {
            OpResult r = results.get(i);
            metrics.counter("karneti.sync.operations", "kind", String.valueOf(ops.get(i).kind()),
                    "status", r.status().name(), "code", r.code() == null ? "none" : r.code()).increment();
        }
        return results;
    }

    private OpResult apply(UUID businessId, UUID userId, String deviceId, Op op) {
        if (op.opId() == null || op.kind() == null) {
            throw new ApiException(400, "VALIDATION_FAILED", "opId and kind are required");
        }
        Instant at = op.occurredAt() == null ? Instant.now() : op.occurredAt();
        return switch (op.kind()) {
            case CUSTOMER -> new OpResult(op.opId(), Outcome.APPLIED, null, null, null, null,
                    customers.create(businessId, op.customerId(), op.name(), op.phone(), op.note()));
            case CREDIT, PAYMENT -> {
                if (op.customerId() == null || op.amount() == null) {
                    throw new ApiException(400, "VALIDATION_FAILED", "customerId and amount are required");
                }
                var r = op.kind() == Kind.CREDIT
                        ? ledger.credit(businessId, userId, op.customerId(), op.opId(), op.amount(), op.note(),
                                op.voiceId(), at, deviceId)
                        : ledger.payment(businessId, userId, op.customerId(), op.opId(), op.amount(), op.note(), at,
                                deviceId);
                yield new OpResult(op.opId(), Outcome.APPLIED, null, null, r.entry(), r.balance(), null);
            }
            case VOICE -> {
                attachVoice(businessId, op.clientVoiceId(), op.entryOperationId());
                yield OpResult.of(op.opId(), Outcome.APPLIED, null, null);
            }
        };
    }

    /** A voice recorded offline is linked to its credit afterwards; the ledger entry itself never changes. */
    void attachVoice(UUID businessId, UUID clientVoiceId, UUID entryOperationId) {
        if (clientVoiceId == null || entryOperationId == null) {
            throw new ApiException(400, "VALIDATION_FAILED", "clientVoiceId and entryOperationId are required");
        }
        int linked = db.sql("""
                        update voice_notes v set ledger_entry_id = e.id, updated_at = now()
                        from ledger_entries e
                        where v.business_id = :b and v.client_voice_id = :v
                          and e.business_id = :b and e.client_operation_id = :o and e.type = 'CREDIT'
                          and (v.ledger_entry_id is null or v.ledger_entry_id = e.id)""")
                .param("b", businessId).param("v", clientVoiceId).param("o", entryOperationId).update();
        if (linked == 0) throw new ApiException(404, "VOICE_NOT_FOUND", "Voice note or credit not found");
    }
}
