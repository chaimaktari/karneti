package tn.karneti.voice;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.ResultActions;
import tn.karneti.support.ApiTestSupport;
import tn.karneti.support.FakeStt;
import tn.karneti.voice.SpeechToTextProvider.Failure;

class VoiceApiTest extends ApiTestSupport {

    @Autowired VoiceWorker worker;
    @Autowired VoiceService voice;
    @Autowired FakeStt stt;
    @Autowired JdbcTemplate jdbc;

    /** Minimal WAV container: enough for the sniffer, never sent anywhere real. */
    static byte[] wav() {
        byte[] b = new byte[64];
        System.arraycopy("RIFF".getBytes(), 0, b, 0, 4);
        System.arraycopy("WAVE".getBytes(), 0, b, 8, 4);
        return b;
    }

    @BeforeEach
    void isolateQueue() {
        jdbc.update("update voice_jobs set done_at = now() where done_at is null");
        stt.script.clear();
        voice.resume();
    }

    Account grocer() throws Exception {
        Account a = merchant();
        call(a, post("/api/v1/onboarding"), Map.of("trade", "GROCERY", "language", "fr")).andExpect(status().isOk());
        return a;
    }

    ResultActions upload(Account a, String clientId, byte[] audio, boolean consent, int durationMs) throws Exception {
        return mvc.perform(multipart("/api/v1/voice-notes").file(new MockMultipartFile("audio", "note.wav", "audio/wav", audio))
                .param("clientVoiceId", clientId).param("consent", Boolean.toString(consent))
                .param("durationMs", Integer.toString(durationMs)).header("Authorization", "Bearer " + a.token()));
    }

    String upload(Account a) throws Exception {
        return read(upload(a, UUID.randomUUID().toString(), wav(), true, 8000).andExpect(status().isAccepted()))
                .get("id").asString();
    }

    ResultActions note(Account a, String id) throws Exception {
        return call(a, get("/api/v1/voice-notes/" + id), null);
    }

    @Test
    void uploadTranscribeReviewAndLinkWithoutTouchingTheAmount() throws Exception {
        Account a = grocer();
        String id = upload(a);
        note(a, id).andExpect(jsonPath("$.state").value("UPLOADED")).andExpect(jsonPath("$.hasAudio").value(true));

        assertThat(worker.runOnce()).isTrue();
        assertThat(worker.runOnce()).isFalse();
        note(a, id).andExpect(jsonPath("$.state").value("TRANSCRIBED"))
                .andExpect(jsonPath("$.transcript").value("zouz kilo tmatem, thletha khobz"))
                .andExpect(jsonPath("$.items.length()").value(2))
                .andExpect(jsonPath("$.items[0].productId").value("tomato"))
                .andExpect(jsonPath("$.items[0].quantity").value(2))
                .andExpect(jsonPath("$.items[0].unit").value("kg"))
                .andExpect(jsonPath("$.items[0].state").value("TO_REVIEW"));

        byte[] audio = call(a, get("/api/v1/voice-notes/" + id + "/audio"), null).andExpect(status().isOk())
                .andExpect(header().string("Cache-Control", "no-store"))
                .andExpect(header().string("Content-Type", "audio/wav"))
                .andReturn().getResponse().getContentAsByteArray();
        assertThat(Arrays.equals(audio, wav())).isTrue();

        long version = read(note(a, id)).get("version").asLong();
        call(a, patch("/api/v1/voice-notes/" + id + "/review"), Map.of("version", version,
                "editedNote", "2 kg de tomates, 3 pains", "items", List.of(
                        Map.of("source", "zouz kilo tmatem", "productId", "tomato", "quantity", "2", "unit", "kg", "state", "CONFIRMED"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.editedNote").value("2 kg de tomates, 3 pains"))
                .andExpect(jsonPath("$.transcript").value("zouz kilo tmatem, thletha khobz"))
                .andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.items[0].state").value("CONFIRMED"));
        call(a, patch("/api/v1/voice-notes/" + id + "/review"), Map.of("version", version, "items", List.of()))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("VERSION_CONFLICT"));
        call(a, patch("/api/v1/voice-notes/" + id + "/review"), Map.of("version", version + 1, "items", List.of(
                Map.of("source", "x", "quantity", "1.0001")))).andExpect(status().isBadRequest());

        String customer = UUID.randomUUID().toString();
        call(a, post("/api/v1/customers"), Map.of("id", customer, "name", "Ahmed"));
        var credit = read(call(a, post("/api/v1/customers/" + customer + "/credits"), Map.of(
                "operationId", UUID.randomUUID().toString(), "amount", "20.000", "note", "2 kg de tomates, 3 pains",
                "voiceId", id, "occurredAt", "2026-12-11T09:41:00Z")).andExpect(status().isCreated()));
        assertThat(credit.get("entry").get("amount").asString()).isEqualTo("20.000");
        assertThat(credit.get("entry").get("voiceId").asString()).isEqualTo(id);
        note(a, id).andExpect(jsonPath("$.ledgerEntryId").value(credit.get("entry").get("id").asString()));
        // One voice note documents one credit.
        call(a, post("/api/v1/customers/" + customer + "/credits"), Map.of("operationId", UUID.randomUUID().toString(),
                "amount", "1.000", "voiceId", id, "occurredAt", "2026-12-11T09:41:00Z"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("VOICE_NOT_FOUND"));
        call(a, get("/api/v1/customers/" + customer), null).andExpect(jsonPath("$.balance").value("20.000"));
    }

    @Test
    void sameClientIdIsIdempotent() throws Exception {
        Account a = grocer();
        String client = UUID.randomUUID().toString();
        String first = read(upload(a, client, wav(), true, 5000)).get("id").asString();
        String again = read(upload(a, client, wav(), true, 5000).andExpect(status().isAccepted())).get("id").asString();
        assertThat(again).isEqualTo(first);
        assertThat(jdbc.queryForObject("select count(*) from voice_jobs where voice_id = ?::uuid", Long.class, first)).isEqualTo(1);
    }

    @Test
    void consentFormatSizeAndDurationAreChecked() throws Exception {
        Account a = grocer();
        int calls = stt.calls.get();
        upload(a, UUID.randomUUID().toString(), wav(), false, 5000).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("CONSENT_REQUIRED"));
        upload(a, UUID.randomUUID().toString(), "not audio at all, just text".getBytes(), true, 5000)
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("AUDIO_INVALID"));
        upload(a, UUID.randomUUID().toString(), wav(), true, 60_001).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("AUDIO_TOO_LONG"));
        upload(a, UUID.randomUUID().toString(), new byte[0], true, 5000).andExpect(status().isBadRequest());
        byte[] big = new byte[10 * 1024 * 1024 + 1];
        System.arraycopy(wav(), 0, big, 0, 12);
        upload(a, UUID.randomUUID().toString(), big, true, 5000).andExpect(status().isPayloadTooLarge());
        assertThat(stt.calls.get()).isEqualTo(calls);
    }

    @Test
    void rateLimitAndServerErrorsRetryBoundedThenFail() throws Exception {
        Account a = grocer();
        String id = upload(a);
        stt.script.add(FakeStt.fail(Failure.RATE_LIMITED));
        stt.script.add(FakeStt.text("litre hlib"));
        worker.runOnce();
        note(a, id).andExpect(jsonPath("$.state").value("UPLOADED"));
        assertThat(worker.runOnce()).as("backoff not elapsed").isFalse();
        jdbc.update("update voice_jobs set run_after = now() where voice_id = ?::uuid", id);
        worker.runOnce();
        note(a, id).andExpect(jsonPath("$.state").value("TRANSCRIBED")).andExpect(jsonPath("$.items[0].productId").value("milk"));

        String other = upload(a);
        for (int i = 0; i < 3; i++) {
            stt.script.add(FakeStt.fail(Failure.TRANSIENT));
            jdbc.update("update voice_jobs set run_after = now() where voice_id = ?::uuid", other);
            worker.runOnce();
        }
        note(a, other).andExpect(jsonPath("$.state").value("FAILED"))
                .andExpect(jsonPath("$.errorCode").value("PROVIDER_UNAVAILABLE"));
        assertThat(jdbc.queryForObject("select attempts from voice_jobs where voice_id = ?::uuid", Integer.class, other))
                .isEqualTo(3);
    }

    @Test
    void emptyTranscriptAndUnknownResultNeedAManualRetry() throws Exception {
        Account a = grocer();
        String id = upload(a);
        stt.script.add(FakeStt.text("  "));
        worker.runOnce();
        note(a, id).andExpect(jsonPath("$.state").value("FAILED")).andExpect(jsonPath("$.errorCode").value("EMPTY_TRANSCRIPT"));
        call(a, post("/api/v1/voice-notes/" + id + "/retry"), null).andExpect(jsonPath("$.state").value("UPLOADED"));
        worker.runOnce();
        note(a, id).andExpect(jsonPath("$.state").value("TRANSCRIBED"));
        call(a, post("/api/v1/voice-notes/" + id + "/retry"), null).andExpect(status().isConflict());

        String timeout = upload(a);
        int before = stt.calls.get();
        stt.script.add(FakeStt.fail(Failure.UNKNOWN_RESULT));
        worker.runOnce();
        assertThat(worker.runOnce()).isFalse();
        assertThat(stt.calls.get() - before).as("no blind paid retry").isEqualTo(1);
        note(a, timeout).andExpect(jsonPath("$.errorCode").value("UNKNOWN_RESULT"));
    }

    @Test
    void paymentRequiredStopsEveryCall() throws Exception {
        Account a = grocer();
        String id = upload(a);
        String queued = upload(a);
        stt.script.add(FakeStt.fail(Failure.PAYMENT_REQUIRED));
        try {
            worker.runOnce();
            note(a, id).andExpect(jsonPath("$.errorCode").value("PROVIDER_PAYMENT_REQUIRED"));
            int calls = stt.calls.get();
            assertThat(worker.runOnce()).isFalse();
            assertThat(stt.calls.get()).isEqualTo(calls);
            note(a, queued).andExpect(jsonPath("$.state").value("UPLOADED"));
            upload(a, UUID.randomUUID().toString(), wav(), true, 5000).andExpect(status().isServiceUnavailable())
                    .andExpect(jsonPath("$.code").value("VOICE_UNAVAILABLE"));
            call(a, post("/api/v1/voice-notes/" + id + "/retry"), null).andExpect(status().isServiceUnavailable());
        } finally {
            voice.resume();
        }
    }

    @Test
    void monthlyQuotaPerBusiness() throws Exception {
        Account a = grocer();
        for (int i = 0; i < 5; i++) upload(a);
        upload(a, UUID.randomUUID().toString(), wav(), true, 5000).andExpect(status().isTooManyRequests())
                .andExpect(jsonPath("$.code").value("QUOTA_EXCEEDED"));
        Account b = grocer();
        upload(b);
    }

    @Test
    void tenantIsolationAndPurge() throws Exception {
        Account a = grocer();
        Account b = grocer();
        String id = upload(a);
        note(b, id).andExpect(status().isNotFound());
        call(b, get("/api/v1/voice-notes/" + id + "/audio"), null).andExpect(status().isNotFound());
        call(b, post("/api/v1/voice-notes/" + id + "/retry"), null).andExpect(status().isNotFound());
        String customer = UUID.randomUUID().toString();
        call(b, post("/api/v1/customers"), Map.of("id", customer, "name", "Salah"));
        call(b, post("/api/v1/customers/" + customer + "/credits"), Map.of("operationId", UUID.randomUUID().toString(),
                "amount", "5.000", "voiceId", id, "occurredAt", "2026-12-11T09:41:00Z")).andExpect(status().isNotFound());
        call(b, get("/api/v1/customers/" + customer), null).andExpect(jsonPath("$.balance").value("0.000"));

        jdbc.update("update voice_notes set retention_until = now() - interval '1 day' where id = ?::uuid", id);
        assertThat(voice.purgeExpired()).isGreaterThanOrEqualTo(1);
        note(a, id).andExpect(jsonPath("$.hasAudio").value(false));
        call(a, get("/api/v1/voice-notes/" + id + "/audio"), null).andExpect(status().isGone());
    }
}
