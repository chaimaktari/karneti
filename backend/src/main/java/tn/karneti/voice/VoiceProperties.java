package tn.karneti.voice;

import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties("karneti.voice")
public record VoiceProperties(
        String deepgramApiKey,
        String deepgramUrl,
        String model,
        String language,
        long maxBytes,
        Duration maxDuration,
        Duration retention,
        int monthlyNotesPerBusiness,
        long globalMonthlySeconds,
        int maxAttempts,
        Duration timeout,
        String storageDir,
        boolean workerEnabled) {

    public boolean enabled() {
        return deepgramApiKey != null && !deepgramApiKey.isBlank();
    }
}
