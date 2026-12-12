package tn.karneti.schema;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.UUID;
import javax.sql.DataSource;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.UncategorizedSQLException;
import tn.karneti.TestcontainersConfiguration;

@Import(TestcontainersConfiguration.class)
@SpringBootTest
@org.springframework.test.context.ActiveProfiles("test")
class SchemaTest {

    @Autowired JdbcTemplate jdbc;
    @Autowired DataSource dataSource;

    UUID user() {
        UUID id = UUID.randomUUID();
        jdbc.update("insert into users(id, login, display_name, password_hash) values (?,?,?,?)", id, "u" + id, "N", "x");
        return id;
    }

    UUID business(UUID owner) {
        UUID id = UUID.randomUUID();
        jdbc.update("insert into businesses(id, owner_id, trade) values (?,?, 'GROCERY')", id, owner);
        return id;
    }

    UUID customer(UUID business) {
        UUID id = UUID.randomUUID();
        jdbc.update("insert into customers(id, business_id, name) values (?,?, 'Client')", id, business);
        return id;
    }

    UUID entry(UUID b, UUID c, UUID actor, String type, String amount, UUID original) {
        UUID id = UUID.randomUUID();
        jdbc.update("""
                insert into ledger_entries(id, business_id, customer_id, type, amount, original_entry_id,
                  client_operation_id, request_hash, reason, occurred_at, actor_user_id, balance_after)
                values (?,?,?,?,?,?,?,?,?,?,?,0)""",
                id, b, c, type, new BigDecimal(amount), original, UUID.randomUUID(), "h",
                original == null ? null : "erreur", Timestamp.from(Instant.now()), actor);
        return id;
    }

    @Test
    void limitDefaultsDisabledAt100() {
        UUID b = business(user());
        var row = jdbc.queryForMap("select limit_enabled, limit_amount, currency from businesses where id = ?", b);
        assertThat(row.get("limit_enabled")).isEqualTo(false);
        assertThat(row.get("limit_amount")).isEqualTo(new BigDecimal("100.000"));
        assertThat(row.get("currency")).isEqualTo("TND");
    }

    @Test
    void numericIsExactAndDeltaSigned() {
        UUID u = user(), b = business(u), c = customer(b);
        UUID credit = entry(b, c, u, "CREDIT", "99.500", null);
        UUID pay = entry(b, c, u, "PAYMENT", "0.001", null);
        assertThat(jdbc.queryForObject("select delta from ledger_entries where id = ?", BigDecimal.class, credit))
                .isEqualTo(new BigDecimal("99.500"));
        assertThat(jdbc.queryForObject("select delta from ledger_entries where id = ?", BigDecimal.class, pay))
                .isEqualTo(new BigDecimal("-0.001"));
        assertThat(jdbc.queryForObject("select sum(delta) from ledger_entries where customer_id = ?", BigDecimal.class, c))
                .isEqualTo(new BigDecimal("99.499"));
    }

    @Test
    void rejectsZeroNegativeAndNegativeBalance() {
        UUID u = user(), b = business(u), c = customer(b);
        assertThatThrownBy(() -> entry(b, c, u, "CREDIT", "0.000", null)).isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> entry(b, c, u, "CREDIT", "-1.000", null)).isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.update("insert into customer_accounts(business_id, customer_id, balance) values (?,?,-0.001)", b, c))
                .isInstanceOf(DataIntegrityViolationException.class);
    }

    @Test
    void tenantCompositeKeysBlockCrossBusinessLinks() {
        UUID u = user(), b1 = business(u), b2 = business(u), c1 = customer(b1);
        assertThatThrownBy(() -> jdbc.update("insert into customer_accounts(business_id, customer_id) values (?,?)", b2, c1))
                .isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> entry(b2, c1, u, "CREDIT", "1.000", null)).isInstanceOf(DataIntegrityViolationException.class);
        UUID credit = entry(b1, c1, u, "CREDIT", "5.000", null);
        UUID c2 = customer(b2);
        assertThatThrownBy(() -> entry(b2, c2, u, "REVERSAL", "5.000", credit)).isInstanceOf(DataIntegrityViolationException.class);
    }

    @Test
    void idempotencyKeyUniquePerBusiness() {
        UUID u = user(), b = business(u), c = customer(b), op = UUID.randomUUID();
        String sql = """
                insert into ledger_entries(id, business_id, customer_id, type, amount, client_operation_id, request_hash, occurred_at, actor_user_id, balance_after)
                values (?,?,?,'CREDIT',1,?, 'h', now(), ?, 0)""";
        jdbc.update(sql, UUID.randomUUID(), b, c, op, u);
        assertThatThrownBy(() -> jdbc.update(sql, UUID.randomUUID(), b, c, op, u)).isInstanceOf(DataIntegrityViolationException.class);
    }

    @Test
    void singleReversalAndReasonRequired() {
        UUID u = user(), b = business(u), c = customer(b);
        UUID credit = entry(b, c, u, "CREDIT", "20.000", null);
        entry(b, c, u, "REVERSAL", "20.000", credit);
        assertThatThrownBy(() -> entry(b, c, u, "REVERSAL", "20.000", credit)).isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> entry(b, c, u, "CREDIT", "1.000", credit)).isInstanceOf(DataIntegrityViolationException.class);
    }

    @Test
    void ledgerIsAppendOnly() {
        UUID u = user(), b = business(u), c = customer(b);
        UUID id = entry(b, c, u, "CREDIT", "1.000", null);
        assertThatThrownBy(() -> jdbc.update("update ledger_entries set note = 'x' where id = ?", id))
                .isInstanceOfAny(DataIntegrityViolationException.class, UncategorizedSQLException.class);
        assertThatThrownBy(() -> jdbc.update("delete from ledger_entries where id = ?", id))
                .isInstanceOfAny(DataIntegrityViolationException.class, UncategorizedSQLException.class);
    }

    @Test
    void lexiconSeedPresent() {
        assertThat(jdbc.queryForObject("select count(*) from lexicon_entries where trade = 'GROCERY'", Integer.class)).isGreaterThanOrEqualTo(3);
    }

    @Test
    void migratesFromEmptyAndUpgradesFromV1() {
        String schema = "upg_" + UUID.randomUUID().toString().substring(0, 8);
        Flyway v1 = Flyway.configure().dataSource(dataSource).schemas(schema).target("1").load();
        assertThat(v1.migrate().migrationsExecuted).isEqualTo(1);
        Flyway latest = Flyway.configure().dataSource(dataSource).schemas(schema).load();
        assertThat(latest.migrate().migrationsExecuted).isGreaterThanOrEqualTo(2);
        assertThat(latest.validateWithResult().validationSuccessful).isTrue();
        assertThat(jdbc.queryForObject(
                "select count(*) from information_schema.tables where table_schema = ? and table_name = 'ledger_entries'",
                Integer.class, schema)).isEqualTo(1);
    }
}
