package tn.karneti.business;

import java.math.BigDecimal;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import tn.karneti.sync.SyncLog;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tn.karneti.common.ApiException;
import tn.karneti.common.Money;

@Service
public class BusinessService {

    public record Profile(UUID businessId, String displayName, Trade trade, String language, String currency,
                          boolean limitEnabled, Money limitAmount, long version, boolean onboardingCompleted) {}

    private record Row(UUID businessId, String displayName, String trade, String language, String currency,
                       boolean limitEnabled, BigDecimal limitAmount, long version, boolean onboarded) {
        Profile profile() {
            return new Profile(businessId, displayName, Trade.valueOf(trade), language, currency, limitEnabled,
                    new Money(limitAmount), version, onboarded);
        }
    }

    private final JdbcClient db;
    private final SyncLog syncLog;

    public BusinessService(JdbcClient db, SyncLog syncLog) {
        this.syncLog = syncLog;
        this.db = db;
    }

    public Profile profile(UUID businessId, UUID userId) {
        return db.sql("""
                select b.id as business_id, u.display_name, b.trade, b.language, b.currency, b.limit_enabled,
                       b.limit_amount, b.version, b.onboarded_at is not null as onboarded
                from businesses b join users u on u.id = ? where b.id = ?""")
                .params(userId, businessId).query(Row.class).optional().map(Row::profile)
                .orElseThrow(() -> new ApiException(404, "NOT_FOUND", "Business not found"));
    }

    /** Idempotent: replaying the same choice changes nothing; the limit is never enabled here. */
    @Transactional
    public Profile onboard(UUID businessId, UUID userId, String trade, String language) {
        Trade t = parseTrade(trade);
        if (!"fr".equals(language) && !"ar".equals(language)) {
            throw new ApiException(400, "VALIDATION_FAILED", "Unsupported language", Map.of("fields", java.util.List.of("language")));
        }
        int changed = db.sql("""
                update businesses set trade = ?, language = ?, onboarded_at = coalesce(onboarded_at, now()),
                       version = version + 1
                where id = ? and (trade <> ? or language <> ? or onboarded_at is null)""")
                .params(t.name(), language, businessId, t.name(), language).update();
        if (changed > 0) {
            db.sql("insert into audit_events(business_id, actor_user_id, action, details) values (?,?, 'ONBOARDING', cast(? as jsonb))")
                    .params(businessId, userId, "{\"trade\":\"" + t.name() + "\",\"language\":\"" + language + "\"}").update();
        }
        return profile(businessId, userId);
    }

    /**
     * Optimistic-locked settings change. Changing the limit never touches balances or history:
     * customers already above a lowered limit keep their balance and can only pay.
     */
    @Transactional
    public Profile update(UUID businessId, UUID userId, long version, Boolean limitEnabled, Money limitAmount,
                          String trade, String language) {
        String role = db.sql("select role from memberships where user_id = ? and business_id = ?")
                .params(userId, businessId).query(String.class).optional().orElse(null);
        if (!"OWNER".equals(role)) {
            throw new ApiException(403, "FORBIDDEN", "Only the owner can change settings");
        }
        Row current = db.sql("""
                select b.id as business_id, u.display_name, b.trade, b.language, b.currency, b.limit_enabled,
                       b.limit_amount, b.version, b.onboarded_at is not null as onboarded
                from businesses b join users u on u.id = ? where b.id = ? for update of b""")
                .params(userId, businessId).query(Row.class).single();
        if (current.version() != version) {
            throw new ApiException(409, "VERSION_CONFLICT", "Settings changed on another device",
                    Map.of("currentVersion", current.version()));
        }
        if (limitAmount != null && !limitAmount.isPositive()) {
            throw new ApiException(400, "INVALID_AMOUNT", "Limit must be greater than zero");
        }
        if (language != null && !"fr".equals(language) && !"ar".equals(language)) {
            throw new ApiException(400, "VALIDATION_FAILED", "Unsupported language", Map.of("fields", java.util.List.of("language")));
        }
        db.sql("""
                update businesses set limit_enabled = ?, limit_amount = ?, trade = ?, language = ?, version = version + 1
                where id = ?""")
                .params(limitEnabled == null ? current.limitEnabled() : limitEnabled,
                        limitAmount == null ? current.limitAmount() : limitAmount.value(),
                        trade == null ? current.trade() : parseTrade(trade).name(),
                        language == null ? current.language() : language, businessId)
                .update();
        db.sql("insert into audit_events(business_id, actor_user_id, action) values (?,?, 'SETTINGS_UPDATE')")
                .params(businessId, userId).update();
        syncLog.record(businessId, "SETTINGS", businessId);
        return profile(businessId, userId);
    }

    static Trade parseTrade(String trade) {
        try {
            return Trade.valueOf(trade);
        } catch (RuntimeException e) {
            throw new ApiException(400, "UNKNOWN_TRADE", "Unknown trade", Map.of("allowed", Trade.values()));
        }
    }
}
