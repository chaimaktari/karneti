package tn.karneti.voice;

import java.math.BigDecimal;

/** Speech-to-text behind one interface so the provider can be swapped or faked in tests. */
public interface SpeechToTextProvider {

    record Transcript(String text, BigDecimal confidence, String model, String language, String requestId,
                      Integer billedMs) {}

    enum Failure {
        /** 402: credit exhausted. Stop all calls; never retry automatically. */
        PAYMENT_REQUIRED,
        /** 429: retry later, bounded. */
        RATE_LIMITED,
        /** 5xx: retry later, bounded. */
        TRANSIENT,
        /** Timeout or broken connection: the provider may have billed, so no automatic retry. */
        UNKNOWN_RESULT,
        /** Other 4xx (bad audio, bad request): retrying cannot help. */
        PERMANENT
    }

    final class SttException extends Exception {
        private final Failure failure;

        public SttException(Failure failure, String message) {
            super(message);
            this.failure = failure;
        }

        public Failure failure() {
            return failure;
        }
    }

    Transcript transcribe(byte[] audio, String contentType) throws SttException;
}
