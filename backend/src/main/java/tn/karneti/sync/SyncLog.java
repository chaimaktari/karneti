package tn.karneti.sync;

import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/**
 * Records a change for /sync/pull. The per-business advisory lock makes sync_changes.seq follow commit order inside a
 * business, so a pull cursor never skips a row committed late. Call it as the last write of the transaction
 * (row locks first, this lock last) to keep lock order deadlock-free.
 */
@Component
public class SyncLog {

    private final JdbcClient db;

    public SyncLog(JdbcClient db) {
        this.db = db;
    }

    public void record(UUID businessId, String entity, UUID entityId) {
        db.sql("select pg_advisory_xact_lock(hashtextextended(?, 0))").param(businessId.toString()).query().singleRow();
        db.sql("insert into sync_changes(business_id, entity, entity_id, payload) values (?, ?, ?, '{}'::jsonb)")
                .params(businessId, entity, entityId).update();
    }
}
