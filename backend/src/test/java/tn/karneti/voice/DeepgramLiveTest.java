package tn.karneti.voice;

import static org.assertj.core.api.Assertions.assertThat;

import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import tn.karneti.lexicon.Lexicon;

/**
 * Opt-in, PAID: one real ar-TN request on a consented recording. Never runs in CI.
 * KARNETI_DEEPGRAM_LIVE=true DEEPGRAM_API_KEY=... KARNETI_VOICE_SAMPLE=/path/note.webm
 * [KARNETI_VOICE_REFERENCE=/path/note.txt] ./mvnw test -Dtest=DeepgramLiveTest
 */
@EnabledIfEnvironmentVariable(named = "KARNETI_DEEPGRAM_LIVE", matches = "true")
class DeepgramLiveTest {

    @Test
    void transcribesAConsentedTunisianSample() throws Exception {
        Path sample = Path.of(System.getenv("KARNETI_VOICE_SAMPLE"));
        byte[] audio = Files.readAllBytes(sample);
        String type = AudioSniffer.contentType(audio);
        assertThat(type).as("supported container").isNotNull();
        var props = new VoiceProperties(System.getenv("DEEPGRAM_API_KEY"), "https://api.deepgram.com/v1/listen",
                "nova-3", "ar-TN", 10_485_760, Duration.ofSeconds(60), Duration.ofDays(30), 1, 60, 1,
                Duration.ofSeconds(60), "target/voice-live", false);
        var t = new DeepgramProvider(props).transcribe(audio, type);
        var lexicon = Lexicon.bundled();
        var items = lexicon.parser(lexicon.trades().get("GROCERY")).parse(t.text());
        System.out.println("transcript: " + t.text() + "\nconfidence: " + t.confidence() + "\nitems: " + items);
        String ref = System.getenv("KARNETI_VOICE_REFERENCE");
        if (ref != null) {
            System.out.printf("WER: %.3f%n", Wer.of(Files.readString(Path.of(ref)), t.text()));
        }
        assertThat(t.text()).isNotBlank();
    }
}
