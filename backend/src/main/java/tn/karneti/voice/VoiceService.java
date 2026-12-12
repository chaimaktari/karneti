package tn.karneti.voice;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tn.karneti.common.ApiException;

/**
 * Voice notes: private audio, original transcript kept apart from the merchant's edited note,
 * detected items for review. Never touches a ledger amount.
 */
@Service
public class VoiceService {

    public record Item(String source, String productId, BigDecimal quantity, String unit, String state) {}

    public record VoiceNoteDto(UUID id, UUID clientVoiceId, String state, String errorCode, String transcript,
                               String editedNote, List<Item> items, Integer durationMs, boolean hasAudio,
                               UUID ledgerEntryId, long version, Instant retentionUntil) {}

    public record Audio(String contentType, byte[] bytes) {}

    private record Row(UUID id, UUID clientVoiceId, String state, String errorCode, String originalTranscript,
                       String editedNote, Integer durationMs, String objectKey, String contentType,
                       UUID ledgerEntryId, long version, Timestamp retentionUntil) {}

    static final Set<String> UNITS = Set.of("kg", "g", "l", "piece", "tray", "pack", "box", "bottle");
    static final Set<String> ITEM_STATES = Set.of("TO_REVIEW", "CONFIRMED", "REMOVED");

    private final JdbcClient db;
    private final VoiceProperties props;
    private final AudioStore store;
    /** Set on a 402 from the provider: no more paid calls until an operator restarts the service. */
    private final AtomicBoolean halted = new AtomicBoolean(false);

    public VoiceService(JdbcClient db, VoiceProperties props, AudioStore store) {
        this.db = db;
        this.props = props;
        this.store = store;
    }

    public boolean available() {
        return props.enabled() && !halted.get();
    }

    void halt() {
        halted.set(true);
    }

    /** Test/operator hook after the provider account was topped up. */
    public void resume() {
        halted.set(false);
    }

    @Transactional
    public VoiceNoteDto upload(UUID businessId, UUID actor, UUID clientVoiceId, boolean consent, Integer durationMs,
                               byte[] audio) {
        if (clientVoiceId == null) throw new ApiException(400, "VALIDATION_FAILED", "clientVoiceId required");
        if (!consent) throw new ApiException(400, "CONSENT_REQUIRED", "Consent is required before sending audio");
        // Serializes uploads of one business (quota check) and makes the client id idempotent.
        db.sql("select id from businesses where id = ? for update").param(businessId).query(UUID.class).single();
        Row existing = db.sql(SELECT + " where business_id = ? and client_voice_id = ?")
                .params(businessId, clientVoiceId).query(Row.class).optional().orElse(null);
        if (existing != null) return dto(businessId, existing);

        if (!available()) throw new ApiException(503, "VOICE_UNAVAILABLE", "Voice transcription is unavailable");
        if (audio == null || audio.length == 0) throw new ApiException(400, "AUDIO_INVALID", "Empty audio");
        if (audio.length > props.maxBytes()) throw new ApiException(413, "AUDIO_TOO_LARGE", "Audio file is too large");
        if (durationMs == null || durationMs <= 0 || durationMs > props.maxDuration().toMillis()) {
            throw new ApiException(400, "AUDIO_TOO_LONG", "Audio must last at most " + props.maxDuration().toSeconds() + " s",
                    Map.of("maxSeconds", props.maxDuration().toSeconds()));
        }
        String contentType = AudioSniffer.contentType(audio);
        if (contentType == null) throw new ApiException(400, "AUDIO_INVALID", "Unsupported audio format");

        long thisMonth = db.sql("""
                select count(*) from voice_notes where business_id = ? and created_at >= date_trunc('month', now())""")
                .param(businessId).query(Long.class).single();
        // shortcut: global budget read without a global lock, may overshoot by a few concurrent notes.
        long globalMs = db.sql("""
                select coalesce(sum(coalesce(billed_ms, duration_ms)), 0) from voice_notes
                where created_at >= date_trunc('month', now()) and state <> 'FAILED'""").query(Long.class).single();
        if (thisMonth >= props.monthlyNotesPerBusiness() || globalMs >= props.globalMonthlySeconds() * 1000) {
            throw new ApiException(429, "QUOTA_EXCEEDED", "Monthly voice quota reached; type the note instead");
        }

        UUID id = UUID.randomUUID();
        String key = store.put(businessId, id, audio);
        try {
            db.sql("""
                    insert into voice_notes(id, business_id, client_voice_id, object_key, content_type, size_bytes,
                      duration_ms, state, consent_at, retention_until)
                    values (?,?,?,?,?,?,?, 'UPLOADED', now(), ?)""")
                    .params(id, businessId, clientVoiceId, key, contentType, audio.length, durationMs,
                            Timestamp.from(Instant.now().plus(props.retention())))
                    .update();
            db.sql("insert into voice_jobs(business_id, voice_id) values (?, ?)").params(businessId, id).update();
            db.sql("insert into audit_events(business_id, actor_user_id, action, target_id) values (?,?,'VOICE_UPLOADED',?)")
                    .params(businessId, actor, id).update();
        } catch (RuntimeException e) {
            store.delete(key);
            throw e;
        }
        return get(businessId, id);
    }

    static final String SELECT = """
            select id, client_voice_id, state, error_code, original_transcript, edited_note, duration_ms, object_key,
                   content_type, ledger_entry_id, version, retention_until from voice_notes""";

    private Row row(UUID businessId, UUID id) {
        return db.sql(SELECT + " where business_id = ? and id = ?").params(businessId, id).query(Row.class).optional()
                .orElseThrow(() -> new ApiException(404, "NOT_FOUND", "Voice note not found"));
    }

    private VoiceNoteDto dto(UUID businessId, Row r) {
        List<Item> items = db.sql("""
                select source_span as source, normalized_name as product_id, quantity, unit, review_state as state
                from detected_items where business_id = ? and voice_id = ? order by position""")
                .params(businessId, r.id()).query(Item.class).list();
        return new VoiceNoteDto(r.id(), r.clientVoiceId(), r.state(), r.errorCode(), r.originalTranscript(),
                r.editedNote(), items, r.durationMs(), r.objectKey() != null, r.ledgerEntryId(), r.version(),
                r.retentionUntil().toInstant());
    }

    public VoiceNoteDto get(UUID businessId, UUID id) {
        return dto(businessId, row(businessId, id));
    }

    public Audio audio(UUID businessId, UUID id) {
        Row r = row(businessId, id);
        if (r.objectKey() == null) throw new ApiException(410, "AUDIO_PURGED", "Audio was deleted after its retention period");
        return new Audio(r.contentType(), store.get(r.objectKey()));
    }

    /** The merchant's corrections; the original transcript is never modified. */
    @Transactional
    public VoiceNoteDto review(UUID businessId, UUID id, long version, String editedNote, List<Item> items) {
        Row r = row(businessId, id);
        if (!"TRANSCRIBED".equals(r.state())) throw new ApiException(409, "NOT_TRANSCRIBED", "Nothing to review yet");
        if (editedNote != null && editedNote.length() > 1000) throw invalid("editedNote");
        List<Item> list = items == null ? List.of() : items;
        if (list.size() > 50) throw invalid("items");
        for (Item i : list) {
            if (i.source() == null || i.source().isBlank() || i.source().length() > 300) throw invalid("items.source");
            if (i.quantity() != null && (i.quantity().signum() <= 0 || i.quantity().stripTrailingZeros().scale() > 3
                    || i.quantity().compareTo(new BigDecimal("999999.999")) > 0)) {
                throw invalid("items.quantity");
            }
            if (i.unit() != null && !UNITS.contains(i.unit())) throw invalid("items.unit");
            if (i.state() != null && !ITEM_STATES.contains(i.state())) throw invalid("items.state");
        }
        int updated = db.sql("update voice_notes set edited_note = ?, version = version + 1, updated_at = now() "
                        + "where business_id = ? and id = ? and version = ?")
                .params(editedNote == null || editedNote.isBlank() ? null : editedNote.strip(), businessId, id, version)
                .update();
        if (updated == 0) throw new ApiException(409, "VERSION_CONFLICT", "Voice note changed elsewhere");
        db.sql("delete from detected_items where business_id = ? and voice_id = ?").params(businessId, id).update();
        insertItems(businessId, id, list);
        return get(businessId, id);
    }

    void insertItems(UUID businessId, UUID voiceId, List<Item> items) {
        int position = 0;
        for (Item i : items) {
            db.sql("""
                    insert into detected_items(id, business_id, voice_id, source_span, normalized_name, quantity, unit,
                      review_state, position) values (?,?,?,?,?,?,?,?,?)""")
                    .params(UUID.randomUUID(), businessId, voiceId, i.source(), i.productId(), i.quantity(), i.unit(),
                            i.state() == null ? "TO_REVIEW" : i.state(), position++)
                    .update();
        }
    }

    @Transactional
    public VoiceNoteDto retry(UUID businessId, UUID id) {
        Row r = row(businessId, id);
        if (!"FAILED".equals(r.state())) throw new ApiException(409, "NOT_RETRYABLE", "Only a failed transcription can be retried");
        if (r.objectKey() == null) throw new ApiException(410, "AUDIO_PURGED", "Audio was deleted after its retention period");
        if (!available()) throw new ApiException(503, "VOICE_UNAVAILABLE", "Voice transcription is unavailable");
        db.sql("update voice_notes set state = 'UPLOADED', error_code = null, updated_at = now() where id = ?")
                .param(id).update();
        db.sql("insert into voice_jobs(business_id, voice_id) values (?, ?)").params(businessId, id).update();
        return get(businessId, id);
    }

    /** Deletes expired audio files; transcripts and notes follow the business retention policy. */
    public int purgeExpired() {
        var expired = db.sql("""
                select id, object_key from voice_notes where object_key is not null and retention_until < now() limit 200""")
                .query((rs, n) -> Map.entry(rs.getObject("id", UUID.class), rs.getString("object_key"))).list();
        for (var e : expired) {
            store.delete(e.getValue());
            db.sql("update voice_notes set object_key = null, updated_at = now() where id = ?").param(e.getKey()).update();
        }
        return expired.size();
    }

    private static ApiException invalid(String field) {
        return new ApiException(400, "VALIDATION_FAILED", "Invalid " + field, Map.of("fields", List.of(field)));
    }
}
