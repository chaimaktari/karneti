package tn.karneti.lexicon;

import java.sql.Array;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.json.JsonMapper;

/**
 * Product vocabulary lives in {@code lexicon_entries} (bundled JSON imported at startup, rows
 * with a higher version added later win), rules come from the bundled JSON.
 */
@Service
public class LexiconService implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(LexiconService.class);

    public record Entry(String id, String fr, String ar, List<String> units, List<String> aliases, int version) {}

    public record Snapshot(String trade, int version, int rulesVersion, boolean full, List<Entry> products,
                           Map<String, List<String>> units, Map<String, List<String>> numbers,
                           Map<String, List<String>> fractions, List<String> conjunctions,
                           List<String> currencies, List<String> negations) {}

    public record Extraction(int lexiconVersion, List<LexiconParser.DetectedItem> items) {}

    private record Cached(int version, LexiconParser parser) {}

    private final JdbcClient db;
    private final Lexicon bundled = Lexicon.bundled();
    private final Map<String, Cached> parsers = new ConcurrentHashMap<>();

    public LexiconService(JdbcClient db) {
        this.db = db;
    }

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        importBundled();
    }

    /** Idempotent: inserts new entries, upgrades older ones, never downgrades a newer row. */
    @Transactional
    public int importBundled() {
        var json = JsonMapper.builder().build();
        int changed = 0;
        for (var e : bundled.trades().entrySet()) {
            for (Lexicon.Product p : e.getValue()) {
                changed += db.sql("""
                        insert into lexicon_entries(id, trade, canonical, aliases, units, version)
                        values (?, ?, ?::jsonb, ?, ?, ?)
                        on conflict (id, trade) do update
                          set canonical = excluded.canonical, aliases = excluded.aliases, units = excluded.units,
                              version = excluded.version
                          where lexicon_entries.version < excluded.version""")
                        .params(p.id(), e.getKey(), json.writeValueAsString(Map.of("fr", p.fr(), "ar", p.ar())),
                                p.aliases().toArray(String[]::new), p.units().toArray(String[]::new), bundled.version())
                        .update();
            }
        }
        if (changed > 0) log.info("Lexicon import: {} entries added or upgraded to v{}", changed, bundled.version());
        return changed;
    }

    public String tradeOf(UUID businessId) {
        return db.sql("select trade from businesses where id = ?").param(businessId).query(String.class).single();
    }

    public int version(String trade) {
        return db.sql("select coalesce(max(version), 0) from lexicon_entries where trade = ?")
                .param(trade).query(Integer.class).single();
    }

    private List<Entry> entries(String trade, int since) {
        return db.sql("""
                select id, canonical->>'fr' as fr, canonical->>'ar' as ar, units, aliases, version
                from lexicon_entries where trade = ? and version > ? order by id""")
                .params(trade, since)
                .query((rs, n) -> new Entry(rs.getString("id"), rs.getString("fr"), rs.getString("ar"),
                        strings(rs, "units"), strings(rs, "aliases"), rs.getInt("version")))
                .list();
    }

    private static List<String> strings(ResultSet rs, String column) throws SQLException {
        Array a = rs.getArray(column);
        return a == null ? List.of() : List.of((String[]) a.getArray());
    }

    /** Full snapshot when {@code since} is absent or stale, otherwise only newer entries. */
    public Snapshot snapshot(String trade, Integer since) {
        int version = version(trade);
        boolean full = since == null || since < 0 || since > version;
        return new Snapshot(trade, version, bundled.version(), full, entries(trade, full ? 0 : since),
                bundled.units(), bundled.numbers(), bundled.fractions(), bundled.conjunctions(),
                bundled.currencies(), bundled.negations());
    }

    public Extraction extract(String trade, String text) {
        int version = version(trade);
        Cached c = parsers.compute(trade, (k, old) -> old != null && old.version() == version ? old
                : new Cached(version, bundled.parser(entries(trade, 0).stream()
                        .map(e -> new Lexicon.Product(e.id(), e.fr(), e.ar(), e.units(), e.aliases())).toList())));
        return new Extraction(c.version(), c.parser().parse(text));
    }
}
