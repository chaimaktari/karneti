package tn.karneti.support;

import java.math.BigDecimal;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.concurrent.atomic.AtomicInteger;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import tn.karneti.voice.SpeechToTextProvider;

/** Scripted speech-to-text for tests: no network, no paid call ever. */
public class FakeStt implements SpeechToTextProvider {

    public final Deque<Object> script = new ArrayDeque<>();
    public final AtomicInteger calls = new AtomicInteger();

    public static Transcript text(String t) {
        return new Transcript(t, new BigDecimal("0.910"), "nova-3", "ar-TN", "req-test", 3200);
    }

    public static SttException fail(Failure f) {
        return new SttException(f, f.name());
    }

    @Override
    public synchronized Transcript transcribe(byte[] audio, String contentType) throws SttException {
        calls.incrementAndGet();
        Object next = script.isEmpty() ? text("zouz kilo tmatem, thletha khobz") : script.poll();
        if (next instanceof SttException e) throw e;
        return (Transcript) next;
    }

    @TestConfiguration(proxyBeanMethods = false)
    public static class Config {
        @Bean
        @Primary
        FakeStt fakeStt() {
            return new FakeStt();
        }
    }
}
