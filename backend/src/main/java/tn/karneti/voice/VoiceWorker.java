package tn.karneti.voice;

import java.time.Duration;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionTemplate;
import tn.karneti.lexicon.LexiconService;
import tn.karneti.voice.SpeechToTextProvider.SttException;

/**
 * Durable PostgreSQL job queue: a job is leased (locked_at) with SKIP LOCKED, the provider is
 * called outside any transaction, then the result is written atomically. Only 429/5xx are
 * retried, with a bounded backoff; 402 stops all calls; an unknown result is never retried blindly.
 */
@Component
@EnableScheduling
@EnableConfigurationProperties(VoiceProperties.class)
public class VoiceWorker {

    private static final Logger log = LoggerFactory.getLogger(VoiceWorker.class);
    static final Duration LEASE = Duration.ofMinutes(5);

    private record Job(long id, UUID businessId, UUID voiceId, int attempts, String objectKey, String contentType) {}

    private final JdbcClient db;
    private final TransactionTemplate tx;
    private final VoiceProperties props;
    private final VoiceService voice;
    private final AudioStore store;
    private final SpeechToTextProvider stt;
    private final LexiconService lexicon;
    /** Counts only (result code), never audio, transcript or business. */
    private final io.micrometer.core.instrument.MeterRegistry metrics;

    public VoiceWorker(JdbcClient db, TransactionTemplate tx, VoiceProperties props, VoiceService voice,
                       AudioStore store, SpeechToTextProvider stt, LexiconService lexicon,
                       io.micrometer.core.instrument.MeterRegistry metrics) {
        this.metrics = metrics;
        this.db = db;
        this.tx = tx;
        this.props = props;
        this.voice = voice;
        this.store = store;
        this.stt = stt;
        this.lexicon = lexicon;
    }

    @Scheduled(fixedDelayString = "2s")
    void poll() {
        if (!props.workerEnabled()) return;
        while (runOnce()) {
            // drain the queue
        }
    }

    @Scheduled(cron = "0 30 3 * * *")
    void purge() {
        if (props.workerEnabled()) voice.purgeExpired();
    }

    /** Processes one due job; false when there is nothing to do (or calls are stopped). */
    public boolean runOnce() {
        if (!voice.available()) return false;
        Job job = tx.execute(s -> {
            Job j = db.sql("""
                    select j.id, j.business_id, j.voice_id, j.attempts, v.object_key, v.content_type
                    from voice_jobs j join voice_notes v on v.id = j.voice_id and v.business_id = j.business_id
                    where j.done_at is null and j.run_after <= now()
                      and (j.locked_at is null or j.locked_at < now() - make_interval(secs => ?::double precision))
                    order by j.id limit 1 for update of j skip locked""")
                    .param(LEASE.toSeconds()).query(Job.class).optional().orElse(null);
            if (j == null) return null;
            db.sql("update voice_jobs set locked_at = now(), attempts = attempts + 1 where id = ?").param(j.id()).update();
            db.sql("update voice_notes set state = 'TRANSCRIBING', updated_at = now() where id = ?").param(j.voiceId()).update();
            return j;
        });
        if (job == null) return false;
        if (job.objectKey() == null) {
            finish(job, "FAILED", "AUDIO_PURGED");
            return true;
        }
        try {
            var t = stt.transcribe(store.get(job.objectKey()), job.contentType());
            if (t.text() == null || t.text().isBlank()) {
                finish(job, "FAILED", "EMPTY_TRANSCRIPT");
                return true;
            }
            metrics.counter("karneti.voice.transcriptions", "result", "TRANSCRIBED").increment();
            tx.executeWithoutResult(s -> {
                db.sql("""
                        update voice_notes set state = 'TRANSCRIBED', error_code = null, original_transcript = ?, model = ?,
                          language = ?, confidence = ?, provider_request_id = ?, billed_ms = ?, updated_at = now()
                        where id = ?""")
                        .params(t.text(), t.model(), t.language(), t.confidence(), t.requestId(), t.billedMs(), job.voiceId())
                        .update();
                var items = lexicon.extract(lexicon.tradeOf(job.businessId()), t.text()).items().stream()
                        .map(i -> new VoiceService.Item(i.source(), i.productId(), i.quantity(), i.unit(), "TO_REVIEW"))
                        .toList();
                db.sql("delete from detected_items where voice_id = ?").param(job.voiceId()).update();
                voice.insertItems(job.businessId(), job.voiceId(), items);
                db.sql("update voice_jobs set done_at = now(), last_error = null where id = ?").param(job.id()).update();
            });
        } catch (SttException e) {
            switch (e.failure()) {
                case PAYMENT_REQUIRED -> {
                    voice.halt();
                    log.error("Voice provider returned 402: all transcription calls stopped until restart");
                    finish(job, "FAILED", "PROVIDER_PAYMENT_REQUIRED");
                }
                case RATE_LIMITED, TRANSIENT -> {
                    if (job.attempts() + 1 < props.maxAttempts()) requeue(job, e.getMessage());
                    else finish(job, "FAILED", "PROVIDER_UNAVAILABLE");
                }
                case UNKNOWN_RESULT -> finish(job, "FAILED", "UNKNOWN_RESULT");
                case PERMANENT -> finish(job, "FAILED", "AUDIO_REJECTED");
            }
        }
        return true;
    }

    private void requeue(Job job, String error) {
        long delay = 10L << Math.min(job.attempts(), 6); // 10 s, 20 s, 40 s…
        tx.executeWithoutResult(s -> {
            db.sql("update voice_jobs set locked_at = null, last_error = ?, run_after = now() + make_interval(secs => ?::double precision) where id = ?")
                    .params(error, delay, job.id()).update();
            db.sql("update voice_notes set state = 'UPLOADED', updated_at = now() where id = ?").param(job.voiceId()).update();
        });
    }

    private void finish(Job job, String state, String code) {
        metrics.counter("karneti.voice.transcriptions", "result", code).increment();
        tx.executeWithoutResult(s -> {
            db.sql("update voice_notes set state = ?, error_code = ?, updated_at = now() where id = ?")
                    .params(state, code, job.voiceId()).update();
            db.sql("update voice_jobs set done_at = now(), last_error = ? where id = ?").params(code, job.id()).update();
        });
    }
}
