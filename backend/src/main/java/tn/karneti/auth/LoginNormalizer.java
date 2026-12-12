package tn.karneti.auth;

import java.util.Locale;
import java.util.regex.Pattern;
import tn.karneti.common.ApiException;

/** Normalizes an identifier: lower-case email, or Tunisian phone as +216XXXXXXXX. */
public final class LoginNormalizer {

    private static final Pattern EMAIL = Pattern.compile("^[^@\\s]{1,64}@[^@\\s]+\\.[^@\\s]{2,}$");
    private static final Pattern PHONE = Pattern.compile("^(?:\\+?216|00216)?([2-9]\\d{7})$");

    private LoginNormalizer() {}

    public static String normalize(String raw) {
        if (raw == null) throw invalid();
        String s = raw.trim();
        if (s.contains("@")) {
            s = s.toLowerCase(Locale.ROOT);
            if (s.length() > 254 || !EMAIL.matcher(s).matches()) throw invalid();
            return s;
        }
        var m = PHONE.matcher(s.replaceAll("[\\s.\\-()]", ""));
        if (!m.matches()) throw invalid();
        return "+216" + m.group(1);
    }

    public static boolean isPhone(String normalized) {
        return normalized.startsWith("+");
    }

    private static ApiException invalid() {
        return new ApiException(400, "INVALID_LOGIN", "Invalid phone number or email");
    }
}
