package tn.karneti.voice;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class WerTest {
    @Test
    void foldedWordErrorRate() {
        assertThat(Wer.of("زوز كيلو طماطم", "زُوز كيلو طماطم")).isZero();
        assertThat(Wer.of("zouz kilo tmatem", "zouz kilo")).isEqualTo(1.0 / 3);
        assertThat(Wer.of("a b", "a x b")).isEqualTo(0.5);
    }
}
