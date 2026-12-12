package tn.karneti.customer;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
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

@Service
public class CustomerService {

    public record CustomerDto(UUID id, String name, String phone, String note, Money balance, long version,
                              boolean archived, Instant updatedAt) {}

    public record Page(List<CustomerDto> items, String nextCursor) {}

    private record Row(UUID id, String name, String phone, String note, BigDecimal balance, long version,
                       Timestamp archivedAt, Timestamp updatedAt, String sortKey, String requestHash) {
        CustomerDto dto() {
            return new CustomerDto(id, name, phone, note, new Money(balance), version, archivedAt != null,
                    updatedAt.toInstant());
        }
    }

    private static final String SELECT = """
            select c.id, c.name, c.phone, c.note, a.balance, c.version, c.archived_at, c.updated_at, c.sort_key, c.request_hash
            from customers c join customer_accounts a on a.customer_id = c.id and a.business_id = c.business_id
            """;

    private final JdbcClient db;
    private final SyncLog syncLog;

    public CustomerService(JdbcClient db, SyncLog syncLog) {
        this.syncLog = syncLog;
        this.db = db;
    }

    static String clean(String s, int max, String field) {
        if (s == null) return null;
        String t = s.strip();
        if (t.isEmpty()) return null;
        if (t.length() > max) {
            throw new ApiException(400, "VALIDATION_FAILED", field + " too long", Map.of("fields", List.of(field)));
        }
        return t;
    }

    static String cleanPhone(String phone) {
        String p = clean(phone, 20, "phone");
        if (p != null && !p.matches("^\\+?[0-9٠-٩ .\\-()]{4,20}$")) {
            throw new ApiException(400, "VALIDATION_FAILED", "Invalid phone", Map.of("fields", List.of("phone")));
        }
        return p;
    }

    /**
     * Creates a customer with a client-generated UUID (offline-compatible) and a zero account,
     * atomically. Replaying the same UUID + payload returns the existing customer.
     */
    @Transactional
    public CustomerDto create(UUID businessId, UUID id, String rawName, String rawPhone, String rawNote) {
        if (id == null) throw new ApiException(400, "VALIDATION_FAILED", "id required", Map.of("fields", List.of("id")));
        String name = clean(rawName, 80, "name");
        if (name == null) throw new ApiException(400, "VALIDATION_FAILED", "Name required", Map.of("fields", List.of("name")));
        String phone = cleanPhone(rawPhone);
        String note = clean(rawNote, 500, "note");
        String hash = TokenService.sha256(name + "\u0000" + Objects.toString(phone, "") + "\u0000" + Objects.toString(note, ""));
        int inserted = db.sql("""
                insert into customers(id, business_id, name, phone, note, search_key, sort_key, request_hash)
                values (?,?,?,?,?,?,?,?) on conflict (id) do nothing""")
                .params(id, businessId, name, phone, note, SearchNormalizer.searchKey(name, phone),
                        SearchNormalizer.fold(name), hash)
                .update();
        if (inserted == 0) {
            var existing = find(businessId, id);
            if (existing == null || !existing.requestHash().equals(hash)) {
                throw new ApiException(409, "IDEMPOTENCY_CONFLICT", "This id was already used with other data");
            }
            return existing.dto();
        }
        db.sql("insert into customer_accounts(business_id, customer_id) values (?,?)").params(businessId, id).update();
        syncLog.record(businessId, "CUSTOMER", id);
        return get(businessId, id);
    }

    private Row find(UUID businessId, UUID id) {
        return db.sql(SELECT + " where c.business_id = ? and c.id = ?").params(businessId, id)
                .query(Row.class).optional().orElse(null);
    }

    /** Unknown and other-tenant ids look the same: 404. */
    public CustomerDto get(UUID businessId, UUID id) {
        Row r = find(businessId, id);
        if (r == null) throw new ApiException(404, "NOT_FOUND", "Customer not found");
        return r.dto();
    }

    /** Most recently active customers (last operation or edit), for the home screen. */
    public List<CustomerDto> recent(UUID businessId, int limit) {
        return db.sql(SELECT + """
                        where c.business_id = ? and c.archived_at is null
                        order by greatest(a.updated_at, c.updated_at) desc, c.id limit ?""")
                .params(businessId, limit).query(Row.class).list().stream().map(Row::dto).toList();
    }

    public Page list(UUID businessId, String query, String cursor, int limit) {
        int size = Math.max(1, Math.min(limit, 100));
        StringBuilder sql = new StringBuilder(SELECT).append(" where c.business_id = :b and c.archived_at is null");
        var spec = new java.util.HashMap<String, Object>();
        spec.put("b", businessId);
        String folded = SearchNormalizer.fold(query);
        if (!folded.isEmpty()) {
            sql.append(" and (c.search_key like :f escape '\\'");
            spec.put("f", "%" + like(folded) + "%");
            String skeleton = SearchNormalizer.skeleton(folded);
            if (skeleton.length() >= 2) {
                sql.append(" or c.search_key like :s escape '\\'");
                spec.put("s", "%" + like(skeleton) + "%");
            }
            sql.append(")");
        }
        if (cursor != null && !cursor.isBlank()) {
            String[] parts;
            try {
                parts = new String(Base64.getUrlDecoder().decode(cursor), StandardCharsets.UTF_8).split("\u0000", 2);
                spec.put("cs", parts[0]);
                spec.put("ci", UUID.fromString(parts[1]));
            } catch (RuntimeException e) {
                throw new ApiException(400, "INVALID_CURSOR", "Invalid cursor");
            }
            sql.append(" and (c.sort_key, c.id) > (:cs, :ci)");
        }
        sql.append(" order by c.sort_key, c.id limit ").append(size + 1);
        List<Row> rows = db.sql(sql.toString()).params(spec).query(Row.class).list();
        String next = null;
        if (rows.size() > size) {
            rows = rows.subList(0, size);
            Row last = rows.get(size - 1);
            next = Base64.getUrlEncoder().withoutPadding()
                    .encodeToString((last.sortKey() + "\u0000" + last.id()).getBytes(StandardCharsets.UTF_8));
        }
        return new Page(rows.stream().map(Row::dto).toList(), next);
    }

    private static String like(String s) {
        return s.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_");
    }

    /** Partial update with optimistic locking; archiving requires a zero balance. */
    @Transactional
    public CustomerDto update(UUID businessId, UUID id, long version, String rawName, String rawPhone, String rawNote,
                              Boolean archived, boolean phoneSet, boolean noteSet) {
        Row current = db.sql(SELECT + " where c.business_id = ? and c.id = ? for update of c, a")
                .params(businessId, id).query(Row.class).optional()
                .orElseThrow(() -> new ApiException(404, "NOT_FOUND", "Customer not found"));
        if (current.version() != version) {
            throw new ApiException(409, "VERSION_CONFLICT", "Customer changed on another device",
                    Map.of("currentVersion", current.version()));
        }
        String name = rawName == null ? current.name() : clean(rawName, 80, "name");
        if (name == null) throw new ApiException(400, "VALIDATION_FAILED", "Name required", Map.of("fields", List.of("name")));
        String phone = phoneSet ? cleanPhone(rawPhone) : current.phone();
        String note = noteSet ? clean(rawNote, 500, "note") : current.note();
        boolean archive = archived == null ? current.archivedAt() != null : archived;
        if (archive && current.archivedAt() == null && current.balance().signum() != 0) {
            throw new ApiException(409, "CUSTOMER_HAS_BALANCE", "Only a customer with zero balance can be archived",
                    Map.of("balance", new Money(current.balance())));
        }
        db.sql("""
                update customers set name = ?, phone = ?, note = ?, search_key = ?, sort_key = ?, version = version + 1,
                  updated_at = now(), archived_at = case when ? then coalesce(archived_at, now()) else null end
                where business_id = ? and id = ?""")
                .params(name, phone, note, SearchNormalizer.searchKey(name, phone), SearchNormalizer.fold(name),
                        archive, businessId, id)
                .update();
        syncLog.record(businessId, "CUSTOMER", id);
        return get(businessId, id);
    }
}
