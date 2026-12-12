package tn.karneti.ledger;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import tn.karneti.sync.SyncLog;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tn.karneti.auth.TokenService;
import tn.karneti.common.ApiException;
import tn.karneti.common.Money;

/**
 * The only writer of money. Used by the REST endpoints and by sync push (P14), so both paths
 * share locking, limit rules and idempotency.
 */
@Service
public class LedgerService {

    public enum Type { CREDIT, PAYMENT, REVERSAL }

    public record Entry(UUID id, long seq, UUID customerId, Type type, Money amount, Money balanceAfter, String note,
                        String reason, UUID originalEntryId, UUID operationId, Instant occurredAt, Instant recordedAt,
                        UUID reversedBy, UUID voiceId) {}

    public record Page(java.util.List<Entry> items, String nextCursor) {}

    public record LimitState(boolean enabled, Money limit, boolean alert, boolean reached) {}

    public record Result(Entry entry, Money balance, LimitState limit) {}

    record EntryRow(UUID id, long seq, UUID customerId, String type, BigDecimal amount, BigDecimal balanceAfter,
                    String note, String reason, UUID originalEntryId, UUID clientOperationId, Timestamp occurredAt,
                    Timestamp recordedAt, String requestHash, UUID reversedBy, UUID voiceId) {
        Entry entry() {
            return new Entry(id, seq, customerId, Type.valueOf(type), new Money(amount), new Money(balanceAfter), note,
                    reason, originalEntryId, clientOperationId, occurredAt.toInstant(), recordedAt.toInstant(), reversedBy, voiceId);
        }
    }

    static final String ENTRY_COLUMNS = """
            id, seq, customer_id, type, amount, balance_after, note, reason, original_entry_id, client_operation_id,
            occurred_at, recorded_at, request_hash,
            (select r.id from ledger_entries r where r.original_entry_id = ledger_entries.id) as reversed_by,
            (select v.id from voice_notes v where v.business_id = ledger_entries.business_id
               and v.ledger_entry_id = ledger_entries.id limit 1) as voice_id""";

    private record BusinessLimit(boolean limitEnabled, BigDecimal limitAmount) {}

    private record Account(BigDecimal balance, Timestamp archivedAt) {}

    private final JdbcClient db;
    private final SyncLog syncLog;

    public LedgerService(JdbcClient db, SyncLog syncLog) {
        this.syncLog = syncLog;
        this.db = db;
    }

    /** Exact rule: alert from 90 % (integer comparison), reached at 100 %. */
    static LimitState limitState(BusinessLimit b, BigDecimal balance) {
        if (!b.limitEnabled()) return new LimitState(false, new Money(b.limitAmount()), false, false);
        boolean reached = balance.compareTo(b.limitAmount()) >= 0;
        boolean alert = balance.multiply(BigDecimal.TEN).compareTo(b.limitAmount().multiply(BigDecimal.valueOf(9))) >= 0;
        return new LimitState(true, new Money(b.limitAmount()), alert, reached);
    }

    public record Command(UUID businessId, UUID actorUserId, UUID customerId, UUID operationId, Type type, Money amount,
                          String note, String reason, UUID originalEntryId, Instant occurredAt, String deviceId,
                          UUID voiceId) {
        public Command(UUID businessId, UUID actorUserId, UUID customerId, UUID operationId, Type type, Money amount,
                       String note, String reason, UUID originalEntryId, Instant occurredAt, String deviceId) {
            this(businessId, actorUserId, customerId, operationId, type, amount, note, reason, originalEntryId,
                    occurredAt, deviceId, null);
        }
    }

    @Transactional
    public Result credit(UUID businessId, UUID actor, UUID customerId, UUID operationId, Money amount, String note,
                         Instant occurredAt, String deviceId) {
        return credit(businessId, actor, customerId, operationId, amount, note, null, occurredAt, deviceId);
    }

    /** {@code voiceId} only links the voice note to the entry; it never changes the amount. */
    @Transactional
    public Result credit(UUID businessId, UUID actor, UUID customerId, UUID operationId, Money amount, String note,
                         UUID voiceId, Instant occurredAt, String deviceId) {
        return apply(new Command(businessId, actor, customerId, operationId, Type.CREDIT, amount, note, null, null,
                occurredAt, deviceId, voiceId));
    }

    @Transactional
    public Result payment(UUID businessId, UUID actor, UUID customerId, UUID operationId, Money amount, String note,
                          Instant occurredAt, String deviceId) {
        return apply(new Command(businessId, actor, customerId, operationId, Type.PAYMENT, amount, note, null, null,
                occurredAt, deviceId));
    }

    /** V1 corrects credits only: one inverse entry of the same amount, with a mandatory reason. */
    @Transactional
    public Result reverse(UUID businessId, UUID actor, UUID entryId, UUID operationId, String reason,
                          Instant occurredAt, String deviceId) {
        if (reason == null || reason.isBlank() || reason.strip().length() > 300) throw invalid("reason");
        Entry original = get(businessId, entryId);
        if (original.type() != Type.CREDIT) {
            throw new ApiException(409, "NOT_REVERSIBLE", "Only credits can be corrected");
        }
        return apply(new Command(businessId, actor, original.customerId(), operationId, Type.REVERSAL, original.amount(),
                null, reason.strip(), entryId, occurredAt, deviceId));
    }

    public Entry get(UUID businessId, UUID entryId) {
        return db.sql("select " + ENTRY_COLUMNS + " from ledger_entries where business_id = ? and id = ?")
                .params(businessId, entryId).query(EntryRow.class).optional()
                .orElseThrow(() -> new ApiException(404, "NOT_FOUND", "Entry not found")).entry();
    }

    /** Newest first, keyset on seq (stable even while entries are appended). */
    public Page history(UUID businessId, UUID customerId, String cursor, int limit) {
        int size = Math.clamp(limit, 1, 100);
        long before = Long.MAX_VALUE;
        if (cursor != null && !cursor.isBlank()) {
            try {
                before = Long.parseLong(cursor);
            } catch (NumberFormatException e) {
                throw new ApiException(400, "INVALID_CURSOR", "Invalid cursor");
            }
        }
        boolean exists = db.sql("select count(*) from customers where business_id = ? and id = ?")
                .params(businessId, customerId).query(Long.class).single() > 0;
        if (!exists) throw new ApiException(404, "NOT_FOUND", "Customer not found");
        var rows = db.sql("select " + ENTRY_COLUMNS
                        + " from ledger_entries where business_id = ? and customer_id = ? and seq < ? order by seq desc limit ?")
                .params(businessId, customerId, before, size + 1).query(EntryRow.class).list();
        var items = rows.stream().limit(size).map(EntryRow::entry).toList();
        return new Page(items, rows.size() > size ? Long.toString(items.getLast().seq()) : null);
    }

    /**
     * Locks business then account (stable order, no deadlock), checks idempotency, limit and balance,
     * appends the entry, updates the projection and writes sync + audit events, atomically.
     */
    @Transactional
    public Result apply(Command c) {
        if (c.operationId() == null) throw invalid("operationId");
        if (c.amount() == null || !c.amount().isPositive()) {
            throw new ApiException(400, "INVALID_AMOUNT", "Amount must be greater than zero");
        }
        if (c.occurredAt() == null) throw invalid("occurredAt");
        String note = c.note() == null || c.note().isBlank() ? null : c.note().strip();
        if (note != null && note.length() > 1000) throw invalid("note");
        String hash = TokenService.sha256(String.join("|", c.customerId().toString(), c.type().name(), c.amount().wire(),
                Objects.toString(note, ""), Objects.toString(c.reason(), ""), Objects.toString(c.originalEntryId(), ""),
                c.occurredAt().toString()) + (c.voiceId() == null ? "" : "|" + c.voiceId()));

        BusinessLimit limit = db.sql("select limit_enabled, limit_amount from businesses where id = ? for update")
                .param(c.businessId()).query(BusinessLimit.class).single();

        EntryRow previous = db.sql("select " + ENTRY_COLUMNS + " from ledger_entries where business_id = ? and client_operation_id = ?")
                .params(c.businessId(), c.operationId()).query(EntryRow.class).optional().orElse(null);
        if (previous != null) {
            if (!previous.requestHash().equals(hash)) {
                throw new ApiException(409, "IDEMPOTENCY_CONFLICT", "This operation id was already used with other data");
            }
            BigDecimal current = currentBalance(c.businessId(), previous.customerId());
            return new Result(previous.entry(), new Money(current), limitState(limit, current));
        }

        if (c.type() == Type.REVERSAL) {
            boolean done = db.sql("select count(*) from ledger_entries where business_id = ? and original_entry_id = ?")
                    .params(c.businessId(), c.originalEntryId()).query(Long.class).single() > 0;
            if (done) throw new ApiException(409, "ALREADY_REVERSED", "This entry was already corrected");
        }

        Account account = db.sql("""
                select a.balance, c.archived_at from customer_accounts a
                join customers c on c.id = a.customer_id and c.business_id = a.business_id
                where a.business_id = ? and a.customer_id = ? for update of a""")
                .params(c.businessId(), c.customerId()).query(Account.class).optional()
                .orElseThrow(() -> new ApiException(404, "NOT_FOUND", "Customer not found"));
        BigDecimal balance = account.balance();
        BigDecimal next = switch (c.type()) {
            case CREDIT -> {
                if (account.archivedAt() != null) {
                    throw new ApiException(409, "CUSTOMER_ARCHIVED", "Customer is archived");
                }
                BigDecimal after = balance.add(c.amount().value());
                if (limit.limitEnabled() && after.compareTo(limit.limitAmount()) > 0) {
                    BigDecimal max = limit.limitAmount().subtract(balance).max(BigDecimal.ZERO);
                    throw new ApiException(409, "CREDIT_LIMIT_EXCEEDED", "Credit limit exceeded", ordered(
                            "balance", new Money(balance), "limit", new Money(limit.limitAmount()), "maxAllowed", new Money(max)));
                }
                yield after;
            }
            case PAYMENT, REVERSAL -> {
                BigDecimal after = balance.subtract(c.amount().value());
                if (after.signum() < 0) {
                    throw new ApiException(409, c.type() == Type.PAYMENT ? "PAYMENT_EXCEEDS_BALANCE" : "REVERSAL_EXCEEDS_BALANCE",
                            "Amount is greater than the balance", ordered("balance", new Money(balance), "maxAllowed", new Money(balance)));
                }
                yield after;
            }
        };

        UUID id = UUID.randomUUID();
        db.sql("""
                insert into ledger_entries(id, business_id, customer_id, type, amount, original_entry_id, client_operation_id,
                  request_hash, reason, note, occurred_at, actor_user_id, device_id, balance_after)
                values (?,?,?,?,?,?,?,?,?,?,?,?,?,?)""")
                .params(id, c.businessId(), c.customerId(), c.type().name(), c.amount().value(), c.originalEntryId(),
                        c.operationId(), hash, c.reason(), note, Timestamp.from(c.occurredAt()), c.actorUserId(),
                        c.deviceId(), next)
                .update();
        if (c.voiceId() != null) {
            int linked = db.sql("update voice_notes set ledger_entry_id = ?, updated_at = now() "
                            + "where business_id = ? and id = ? and ledger_entry_id is null")
                    .params(id, c.businessId(), c.voiceId()).update();
            if (linked == 0) throw new ApiException(404, "VOICE_NOT_FOUND", "Voice note not found or already used");
        }
        db.sql("update customer_accounts set balance = ?, version = version + 1, updated_at = now() where business_id = ? and customer_id = ?")
                .params(next, c.businessId(), c.customerId()).update();
        db.sql("insert into audit_events(business_id, actor_user_id, action, target_id) values (?,?,?,?)")
                .params(c.businessId(), c.actorUserId(), "LEDGER_" + c.type().name(), id).update();
        syncLog.record(c.businessId(), "LEDGER", id);
        EntryRow row = db.sql("select " + ENTRY_COLUMNS + " from ledger_entries where id = ?").param(id).query(EntryRow.class).single();
        return new Result(row.entry(), new Money(next), limitState(limit, next));
    }

    private BigDecimal currentBalance(UUID businessId, UUID customerId) {
        return db.sql("select balance from customer_accounts where business_id = ? and customer_id = ?")
                .params(businessId, customerId).query(BigDecimal.class).single();
    }

    private static Map<String, Object> ordered(Object... kv) {
        var m = new LinkedHashMap<String, Object>();
        for (int i = 0; i < kv.length; i += 2) m.put((String) kv[i], kv[i + 1]);
        return m;
    }

    private static ApiException invalid(String field) {
        return new ApiException(400, "VALIDATION_FAILED", "Invalid " + field, Map.of("fields", java.util.List.of(field)));
    }
}
