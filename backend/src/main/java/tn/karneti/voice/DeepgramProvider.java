package tn.karneti.voice;

import java.io.IOException;
import java.math.BigDecimal;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.http.HttpTimeoutException;
import java.nio.charset.StandardCharsets;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * Deepgram pre-recorded API: POST {url}?model=nova-3&language=ar-TN with the raw audio and its
 * real content type, "Authorization: Token <server key>". The key never leaves the server.
 */
@Component
public class DeepgramProvider implements SpeechToTextProvider {

    private final VoiceProperties props;
    private final HttpClient http;
    private final JsonMapper json = JsonMapper.builder().build();

    public DeepgramProvider(VoiceProperties props) {
        this.props = props;
        this.http = HttpClient.newBuilder().connectTimeout(props.timeout()).build();
    }

    URI uri() {
        return URI.create(props.deepgramUrl() + "?model=" + enc(props.model()) + "&language=" + enc(props.language())
                + "&smart_format=false&punctuate=true");
    }

    private static String enc(String s) {
        return URLEncoder.encode(s, StandardCharsets.UTF_8);
    }

    @Override
    public Transcript transcribe(byte[] audio, String contentType) throws SttException {
        if (!props.enabled()) throw new SttException(Failure.PERMANENT, "Voice provider not configured");
        HttpRequest req = HttpRequest.newBuilder(uri())
                .timeout(props.timeout())
                .header("Authorization", "Token " + props.deepgramApiKey())
                .header("Content-Type", contentType)
                .POST(HttpRequest.BodyPublishers.ofByteArray(audio))
                .build();
        HttpResponse<String> res;
        try {
            res = http.send(req, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        } catch (HttpTimeoutException e) {
            throw new SttException(Failure.UNKNOWN_RESULT, "Timeout");
        } catch (IOException e) {
            throw new SttException(Failure.UNKNOWN_RESULT, "Connection error");
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new SttException(Failure.UNKNOWN_RESULT, "Interrupted");
        }
        int s = res.statusCode();
        if (s == 402) throw new SttException(Failure.PAYMENT_REQUIRED, "Provider credit exhausted");
        if (s == 429) throw new SttException(Failure.RATE_LIMITED, "Provider rate limit");
        if (s >= 500) throw new SttException(Failure.TRANSIENT, "Provider error " + s);
        if (s >= 400) throw new SttException(Failure.PERMANENT, "Provider rejected the audio (" + s + ")");
        try {
            JsonNode root = json.readTree(res.body());
            JsonNode alt = root.path("results").path("channels").path(0).path("alternatives").path(0);
            JsonNode meta = root.path("metadata");
            Integer billed = meta.path("duration").isNumber()
                    ? (int) Math.round(meta.path("duration").asDouble() * 1000) : null;
            return new Transcript(alt.path("transcript").asString(""),
                    clampConfidence(alt.path("confidence").isNumber() ? alt.path("confidence").decimalValue() : null),
                    props.model(), props.language(),
                    meta.path("request_id").isMissingNode() ? null : meta.path("request_id").asString(), billed);
        } catch (RuntimeException e) {
            throw new SttException(Failure.UNKNOWN_RESULT, "Unreadable provider response");
        }
    }

    static BigDecimal clampConfidence(BigDecimal c) {
        return c == null ? null : c.max(BigDecimal.ZERO).min(BigDecimal.ONE);
    }
}
