package tn.karneti.voice;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import tn.karneti.voice.SpeechToTextProvider.Failure;
import tn.karneti.voice.SpeechToTextProvider.SttException;

/** Adapter contract against a local HTTP server standing in for Deepgram (no network, no cost). */
class DeepgramProviderTest {

    HttpServer server;
    final AtomicReference<Integer> status = new AtomicReference<>(200);
    final AtomicReference<String> body = new AtomicReference<>("");
    final AtomicReference<Long> delayMs = new AtomicReference<>(0L);
    final AtomicReference<String> seenAuth = new AtomicReference<>();
    final AtomicReference<String> seenType = new AtomicReference<>();
    final AtomicReference<String> seenQuery = new AtomicReference<>();
    final AtomicReference<Integer> seenBytes = new AtomicReference<>();

    @BeforeEach
    void start() throws Exception {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/v1/listen", ex -> {
            seenAuth.set(ex.getRequestHeaders().getFirst("Authorization"));
            seenType.set(ex.getRequestHeaders().getFirst("Content-Type"));
            seenQuery.set(ex.getRequestURI().getQuery());
            seenBytes.set(ex.getRequestBody().readAllBytes().length);
            try {
                Thread.sleep(delayMs.get());
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
            }
            byte[] out = body.get().getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().add("Content-Type", "application/json");
            ex.sendResponseHeaders(status.get(), out.length == 0 ? -1 : out.length);
            if (out.length > 0) ex.getResponseBody().write(out);
            ex.close();
        });
        server.start();
    }

    @AfterEach
    void stop() {
        server.stop(0);
    }

    DeepgramProvider provider(String key) {
        return new DeepgramProvider(new VoiceProperties(key, "http://127.0.0.1:" + server.getAddress().getPort() + "/v1/listen",
                "nova-3", "ar-TN", 10_485_760, Duration.ofSeconds(60), Duration.ofDays(30), 200, 36_000, 3,
                Duration.ofMillis(800), "target/voice-unused", false));
    }

    @Test
    void sendsRealContentTypeServerKeyAndModel() throws Exception {
        body.set("""
                {"metadata":{"request_id":"r-1","duration":3.25},
                 "results":{"channels":[{"alternatives":[{"transcript":"زوز كيلو طماطم","confidence":0.93}]}]}}""");
        var t = provider("dg-test-key").transcribe(new byte[] {1, 2, 3}, "audio/webm");
        assertThat(t.text()).isEqualTo("زوز كيلو طماطم");
        assertThat(t.confidence()).isEqualByComparingTo("0.93");
        assertThat(t.requestId()).isEqualTo("r-1");
        assertThat(t.billedMs()).isEqualTo(3250);
        assertThat(seenAuth.get()).isEqualTo("Token dg-test-key");
        assertThat(seenType.get()).isEqualTo("audio/webm");
        assertThat(seenQuery.get()).contains("model=nova-3").contains("language=ar-TN");
        assertThat(seenBytes.get()).isEqualTo(3);
    }

    @Test
    void emptyTranscriptIsReturnedAsEmpty() throws Exception {
        body.set("{\"results\":{\"channels\":[{\"alternatives\":[{\"transcript\":\"\"}]}]}}");
        assertThat(provider("k").transcribe(new byte[] {1}, "audio/ogg").text()).isEmpty();
    }

    void expect(int code, Failure failure) {
        status.set(code);
        body.set("{\"err_code\":\"X\"}");
        assertThatThrownBy(() -> provider("k").transcribe(new byte[] {1}, "audio/ogg"))
                .isInstanceOfSatisfying(SttException.class, e -> assertThat(e.failure()).isEqualTo(failure));
    }

    @Test
    void mapsProviderErrors() {
        expect(402, Failure.PAYMENT_REQUIRED);
        expect(429, Failure.RATE_LIMITED);
        expect(503, Failure.TRANSIENT);
        expect(400, Failure.PERMANENT);
    }

    @Test
    void timeoutIsAnUnknownResult() {
        delayMs.set(2_000L);
        assertThatThrownBy(() -> provider("k").transcribe(new byte[] {1}, "audio/ogg"))
                .isInstanceOfSatisfying(SttException.class, e -> assertThat(e.failure()).isEqualTo(Failure.UNKNOWN_RESULT));
    }

    @Test
    void garbageResponseIsAnUnknownResult() {
        body.set("<html>");
        assertThatThrownBy(() -> provider("k").transcribe(new byte[] {1}, "audio/ogg"))
                .isInstanceOfSatisfying(SttException.class, e -> assertThat(e.failure()).isEqualTo(Failure.UNKNOWN_RESULT));
    }

    @Test
    void noKeyNoCall() {
        assertThatThrownBy(() -> provider("").transcribe(new byte[] {1}, "audio/ogg")).isInstanceOf(SttException.class);
        assertThat(seenAuth.get()).isNull();
    }
}
