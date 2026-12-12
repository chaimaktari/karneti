package tn.karneti.common;

import com.fasterxml.jackson.annotation.JsonCreator;
import com.fasterxml.jackson.annotation.JsonValue;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.regex.Pattern;

/**
 * Exact non-negative TND amount, scale 3, stored as NUMERIC(18,3).
 * Wire form is a JSON string "20.000". Upper bound matches the Flutter client
 * (999 999 999.999) so every value is exact on all platforms.
 */
@io.swagger.v3.oas.annotations.media.Schema(type = "string", pattern = "^\\d{1,9}\\.\\d{3}$", example = "20.000",
        description = "Exact TND amount, 3 decimals, as a string")
public record Money(BigDecimal value) implements Comparable<Money> {

    public static final BigDecimal MAX = new BigDecimal("999999999.999");
    public static final Money ZERO = new Money(BigDecimal.ZERO);
    private static final Pattern WIRE = Pattern.compile("^\\d{1,9}\\.\\d{3}$");

    public Money {
        if (value == null || value.signum() < 0 || value.compareTo(MAX) > 0 || value.stripTrailingZeros().scale() > 3) {
            throw new ApiException(400, "INVALID_AMOUNT", "Invalid amount");
        }
        value = value.setScale(3, RoundingMode.UNNECESSARY);
    }

    @JsonCreator
    public static Money parse(String wire) {
        if (wire == null || !WIRE.matcher(wire).matches()) {
            throw new ApiException(400, "INVALID_AMOUNT", "Amount must be a string with 3 decimals");
        }
        return new Money(new BigDecimal(wire));
    }

    @JsonValue
    public String wire() {
        return value.toPlainString();
    }

    public boolean isPositive() {
        return value.signum() > 0;
    }

    public Money plus(Money o) {
        return new Money(value.add(o.value));
    }

    /** Throws INVALID_AMOUNT if the result would be negative. */
    public Money minus(Money o) {
        return new Money(value.subtract(o.value));
    }

    @Override
    public int compareTo(Money o) {
        return value.compareTo(o.value);
    }

    @Override
    public String toString() {
        return wire();
    }
}
