package tn.karneti.dashboard;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import tn.karneti.auth.CurrentUser;
import tn.karneti.common.Money;
import tn.karneti.customer.CustomerService;

/** UI 07: one aggregate query plus the recent customers; no per-customer queries. */
@RestController
@RequestMapping("/api/v1/dashboard")
public class DashboardController {

    public record Settings(boolean limitEnabled, Money limitAmount, long version) {}

    public record Dashboard(Money totalOwed, long debtors, List<CustomerService.CustomerDto> recent, Settings settings) {}

    private record Totals(BigDecimal total, long debtors, boolean limitEnabled, BigDecimal limitAmount, long version) {}

    private final JdbcClient db;
    private final CustomerService customers;

    public DashboardController(JdbcClient db, CustomerService customers) {
        this.db = db;
        this.customers = customers;
    }

    @GetMapping
    Dashboard get() {
        UUID business = CurrentUser.get().businessId();
        Totals t = db.sql("""
                select coalesce(sum(a.balance) filter (where a.balance > 0), 0) as total,
                       count(a.customer_id) filter (where a.balance > 0) as debtors,
                       b.limit_enabled, b.limit_amount, b.version
                from businesses b
                left join customer_accounts a on a.business_id = b.id
                where b.id = ?
                group by b.id""").param(business).query(Totals.class).single();
        return new Dashboard(new Money(t.total()), t.debtors(), customers.recent(business, 5),
                new Settings(t.limitEnabled(), new Money(t.limitAmount()), t.version()));
    }
}
