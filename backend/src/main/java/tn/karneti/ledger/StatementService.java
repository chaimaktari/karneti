package tn.karneti.ledger;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tn.karneti.common.ApiException;
import tn.karneti.common.Money;
import tn.karneti.ledger.LedgerService.Type;

/**
 * Data for statements and receipts, rendered to PDF by the app. Period on occurred_at (the date the
 * merchant sees); totals always cover the whole period, lines are bounded. Never audio or public URLs.
 */
@Service
public class StatementService {

    static final int MAX_LINES = 1000;

    public record Line(UUID id, Type type, Money amount, Money balance, Instant occurredAt, String note, String reason,
                       UUID originalEntryId, UUID reversedBy) {}

    public record Totals(Money credits, Money payments, Money corrections) {}

    public record Statement(UUID customerId, String customerName, String merchantName, Instant from, Instant to,
                            Money openingBalance, Totals totals, Money closingBalance, Money currentBalance,
                            List<Line> lines, boolean truncated, Instant generatedAt) {}

    public record Receipt(String merchantName, UUID customerId, String customerName, Line entry,
                          Money customerBalance, Instant generatedAt) {}

    private record Row(UUID id, String type, BigDecimal amount, BigDecimal balanceAfter, Timestamp occurredAt,
                       String note, String reason, UUID originalEntryId, UUID reversedBy) {}

    private record Head(String customerName, String merchantName, BigDecimal balance) {}

    private final JdbcClient db;

    public StatementService(JdbcClient db) {
        this.db = db;
    }

    private Head head(UUID businessId, UUID customerId) {
        return db.sql("""
                select c.name as customer_name, u.display_name as merchant_name, a.balance
                from customers c join customer_accounts a on a.business_id = c.business_id and a.customer_id = c.id
                join businesses b on b.id = c.business_id join users u on u.id = b.owner_id
                where c.business_id = ? and c.id = ?""")
                .params(businessId, customerId).query(Head.class).optional()
                .orElseThrow(() -> new ApiException(404, "NOT_FOUND", "Customer not found"));
    }

    @Transactional(readOnly = true)
    public Statement statement(UUID businessId, UUID customerId, Instant from, Instant to) {
        if (from != null && to != null && from.isAfter(to)) {
            throw new ApiException(400, "INVALID_PERIOD", "from must be before to");
        }
        Head head = head(businessId, customerId);
        Timestamp lo = from == null ? null : Timestamp.from(from);
        Timestamp hi = to == null ? null : Timestamp.from(to);
        BigDecimal opening = lo == null ? BigDecimal.ZERO : db.sql("""
                select coalesce(sum(delta), 0) from ledger_entries
                where business_id = ? and customer_id = ? and occurred_at < ?""")
                .params(businessId, customerId, lo).query(BigDecimal.class).single();
        Map<String, Object> sums = db.sql("""
                select coalesce(sum(amount) filter (where type = 'CREDIT'), 0) as credits,
                       coalesce(sum(amount) filter (where type = 'PAYMENT'), 0) as payments,
                       coalesce(sum(amount) filter (where type = 'REVERSAL'), 0) as corrections,
                       count(*) as n
                from ledger_entries where business_id = ? and customer_id = ?
                  and (?::timestamptz is null or occurred_at >= ?) and (?::timestamptz is null or occurred_at <= ?)""")
                .params(businessId, customerId, lo, lo, hi, hi).query().singleRow();
        BigDecimal credits = (BigDecimal) sums.get("credits");
        BigDecimal payments = (BigDecimal) sums.get("payments");
        BigDecimal corrections = (BigDecimal) sums.get("corrections");
        long count = ((Number) sums.get("n")).longValue();
        BigDecimal closing = opening.add(credits).subtract(payments).subtract(corrections);
        if (opening.signum() < 0 || closing.signum() < 0) {
            // Only possible when device clocks put a payment before its credit; the period cuts between them.
            throw new ApiException(422, "PERIOD_AMBIGUOUS", "Choose a wider period");
        }
        // Server order (seq) with the authoritative balance after each line; when bounded, the most recent lines.
        List<Line> lines = new ArrayList<>(db.sql("""
                select * from (
                  select id, type, amount, balance_after, occurred_at, note, reason, original_entry_id, seq,
                         (select r.id from ledger_entries r where r.original_entry_id = e.id) as reversed_by
                  from ledger_entries e where business_id = ? and customer_id = ?
                    and (?::timestamptz is null or occurred_at >= ?) and (?::timestamptz is null or occurred_at <= ?)
                  order by seq desc limit ?) t
                order by seq""")
                .params(businessId, customerId, lo, lo, hi, hi, MAX_LINES).query(Row.class).list()
                .stream().map(r -> line(r, r.balanceAfter())).toList());
        return new Statement(customerId, head.customerName(), head.merchantName(), from, to, new Money(opening),
                new Totals(new Money(credits), new Money(payments), new Money(corrections)), new Money(closing),
                new Money(head.balance()), lines, count > lines.size(), Instant.now());
    }

    @Transactional(readOnly = true)
    public Receipt receipt(UUID businessId, UUID entryId) {
        record R(UUID customerId, String type, BigDecimal amount, BigDecimal balanceAfter,
                 Timestamp occurredAt, String note, String reason, UUID originalEntryId, UUID reversedBy) {}
        R r = db.sql("""
                select customer_id, type, amount, balance_after, occurred_at, note, reason, original_entry_id,
                       (select x.id from ledger_entries x where x.original_entry_id = e.id) as reversed_by
                from ledger_entries e where business_id = ? and id = ?""")
                .params(businessId, entryId).query(R.class).optional()
                .orElseThrow(() -> new ApiException(404, "NOT_FOUND", "Entry not found"));
        Head head = head(businessId, r.customerId());
        Line line = line(new Row(entryId, r.type(), r.amount(), r.balanceAfter(), r.occurredAt(), r.note(), r.reason(),
                r.originalEntryId(), r.reversedBy()), r.balanceAfter());
        return new Receipt(head.merchantName(), r.customerId(), head.customerName(), line, new Money(head.balance()),
                Instant.now());
    }

    private static Line line(Row r, BigDecimal balance) {
        return new Line(r.id(), Type.valueOf(r.type()), new Money(r.amount()), new Money(balance),
                r.occurredAt().toInstant(), r.note(), r.reason(), r.originalEntryId(), r.reversedBy());
    }
}
