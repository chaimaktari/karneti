package tn.karneti.customer;

import java.text.Normalizer;
import java.util.Locale;
import java.util.Map;

/**
 * Name search folding shared with the Flutter client (same vectors in both test suites):
 * lower-case, no accents, unified Arabic letters, and a consonant "skeleton" so that
 * "Mohamed", "Mo7amed" and "محمد" all reduce to "mhmd".
 */
public final class SearchNormalizer {

    private static final Map<Character, String> AR_TO_LATIN = Map.ofEntries(
            Map.entry('ا', "a"), Map.entry('ب', "b"), Map.entry('ت', "t"), Map.entry('ث', "th"),
            Map.entry('ج', "j"), Map.entry('ح', "h"), Map.entry('خ', "kh"), Map.entry('د', "d"),
            Map.entry('ذ', "dh"), Map.entry('ر', "r"), Map.entry('ز', "z"), Map.entry('س', "s"),
            Map.entry('ش', "ch"), Map.entry('ص', "s"), Map.entry('ض', "d"), Map.entry('ط', "t"),
            Map.entry('ظ', "dh"), Map.entry('ع', "a"), Map.entry('غ', "gh"), Map.entry('ف', "f"),
            Map.entry('ق', "k"), Map.entry('ك', "k"), Map.entry('ل', "l"), Map.entry('م', "m"),
            Map.entry('ن', "n"), Map.entry('ه', "h"), Map.entry('و', "w"), Map.entry('ي', "y"),
            Map.entry('ء', ""), Map.entry('ڨ', "g"), Map.entry('پ', "p"), Map.entry('ڤ', "v"));

    private SearchNormalizer() {}

    /** Lower-case, accent-free, unified Arabic forms, Arabic-Indic digits to ASCII, single spaces. */
    public static String fold(String s) {
        if (s == null) return "";
        String n = Normalizer.normalize(s.toLowerCase(Locale.ROOT), Normalizer.Form.NFD);
        StringBuilder b = new StringBuilder(n.length());
        for (char c : n.toCharArray()) {
            if (Character.getType(c) == Character.NON_SPACING_MARK) continue; // accents + Arabic harakat
            if (c == 'ـ') continue; // tatweel
            switch (c) {
                case 'أ', 'إ', 'آ', 'ٱ' -> b.append('ا');
                case 'ة' -> b.append('ه');
                case 'ى' -> b.append('ي');
                case 'ؤ' -> b.append('و');
                case 'ئ' -> b.append('ي');
                default -> {
                    if (c >= '٠' && c <= '٩') b.append((char) ('0' + (c - '٠')));
                    else if (c >= '۰' && c <= '۹') b.append((char) ('0' + (c - '۰')));
                    else b.append(Character.isLetterOrDigit(c) ? c : ' ');
                }
            }
        }
        return b.toString().trim().replaceAll("\\s+", " ");
    }

    /** Consonant skeleton of a folded string, Arabic and Arabizi mapped to Latin. */
    public static String skeleton(String folded) {
        StringBuilder latin = new StringBuilder();
        for (char c : folded.toCharArray()) {
            String m = AR_TO_LATIN.get(c);
            if (m != null) latin.append(m);
            else latin.append(switch (c) {
                case '7' -> "h";
                case '3', '2' -> "a";
                case '9' -> "k";
                case '5' -> "kh";
                case '8' -> "gh";
                case 'q' -> "k";
                default -> String.valueOf(c);
            });
        }
        return latin.toString()
                .replace("kh", "h").replace("ch", "s").replace("sh", "s").replace("dh", "d").replace("th", "t").replace("gh", "g")
                .replaceAll("[aeiouyw]", "")
                .replaceAll("(.)\\1+", "$1")
                .replaceAll("(\\S{2,})h\\b", "$1") // final taa marbuta / h is noise in both scripts
                .replaceAll("\\s+", " ").trim();
    }

    public static String phoneDigits(String phone) {
        return phone == null ? "" : fold(phone).replaceAll("\\D", "");
    }

    public static String searchKey(String name, String phone) {
        String f = fold(name);
        return f + " | " + skeleton(f) + " | " + phoneDigits(phone);
    }
}
