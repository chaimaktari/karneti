package tn.karneti.common;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import tools.jackson.databind.json.JsonMapper;

class MoneyTest {

    @Test
    void parsesWireFormAndAddsExactly() {
        assertThat(Money.parse("0.001").wire()).isEqualTo("0.001");
        assertThat(Money.parse("99.500").plus(Money.parse("0.500"))).isEqualTo(Money.parse("100.000"));
        assertThat(Money.parse("75.000").plus(Money.parse("20.000")).wire()).isEqualTo("95.000");
        assertThat(Money.parse("999999999.999").value()).isEqualTo(Money.MAX);
    }

    @ParameterizedTest
    @ValueSource(strings = {"-1.000", "1.0000", "1.5", "20", "1,500", "abc", "", "1000000000.000", "1e3"})
    void rejectsInvalidWire(String s) {
        assertThatThrownBy(() -> Money.parse(s)).isInstanceOf(ApiException.class);
    }

    @Test
    void neverNegative() {
        assertThatThrownBy(() -> Money.ZERO.minus(Money.parse("0.001"))).isInstanceOf(ApiException.class);
    }

    @Test
    void jsonIsAString() throws Exception {
        var mapper = JsonMapper.builder().build();
        assertThat(mapper.writeValueAsString(Money.parse("20.000"))).isEqualTo("\"20.000\"");
        assertThat(mapper.readValue("\"20.500\"", Money.class)).isEqualTo(Money.parse("20.500"));
    }
}
