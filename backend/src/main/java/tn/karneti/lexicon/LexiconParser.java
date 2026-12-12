package tn.karneti.lexicon;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import tn.karneti.customer.SearchNormalizer;

/**
 * Deterministic extraction of (product, quantity, unit) from a free-text note in Tunisian
 * Arabic, Arabizi or French. Never produces a price or an amount; never invents a quantity
 * or a unit: anything missing stays null and the item is flagged for review. The note
 * itself is never changed, so unknown words remain in it.
 */
public final class LexiconParser {

    public record DetectedItem(int start, int end, String source, String productId, String nameFr, String nameAr,
                               BigDecimal quantity, String unit, boolean needsReview) {}

    private enum Kind { NUM, FRACTION, UNIT, CONJ, NEG, CURRENCY, WORD, SEP }

    private record Tok(Kind kind, int start, int end, String text, BigDecimal value, String unit) {}

    private record Alias(String[] words, Lexicon.Product product) {}

    // A word, optionally with decimal/fraction parts between digits ("1,5", "1/2").
    private static final Pattern TOKEN = Pattern.compile("[\\p{L}\\p{M}\\p{N}]+(?:[.,٫/]\\p{N}+)*");
    private static final Pattern NUMBER = Pattern.compile("\\d+(?:\\.\\d+)?");
    private static final Pattern RATIO = Pattern.compile("(\\d+)/(\\d+)");
    private static final Pattern GLUED = Pattern.compile("(\\d+(?:\\.\\d+)?)(\\D+)");
    private static final Pattern HARD_SEPARATOR = Pattern.compile("[,،;؛.!?\\n+]");
    private static final BigDecimal MAX_QUANTITY = new BigDecimal("999999.999");

    private final Map<String, String> units = new HashMap<>();
    private final Map<String, BigDecimal> numbers = new HashMap<>();
    private final Map<String, BigDecimal> fractions = new HashMap<>();
    private final Set<String> conjunctions = new HashSet<>();
    private final Set<String> negations = new HashSet<>();
    private final Set<String> currencies = new HashSet<>();
    private final Map<String, List<Alias>> aliases = new HashMap<>();

    public LexiconParser(Map<String, List<String>> units, Map<String, List<String>> numbers,
                         Map<String, List<String>> fractions, List<String> conjunctions, List<String> currencies,
                         List<String> negations, List<Lexicon.Product> products) {
        units.forEach((code, list) -> list.forEach(a -> this.units.put(fold(a), code)));
        numbers.forEach((n, list) -> list.forEach(a -> this.numbers.put(fold(a), new BigDecimal(n))));
        fractions.forEach((n, list) -> list.forEach(a -> this.fractions.put(fold(a), new BigDecimal(n))));
        conjunctions.forEach(a -> this.conjunctions.add(fold(a)));
        negations.forEach(a -> this.negations.add(fold(a)));
        currencies.forEach(a -> this.currencies.add(fold(a)));
        for (Lexicon.Product p : products) {
            for (String a : p.aliases()) {
                String[] words = fold(a).split(" ");
                if (words[0].isEmpty()) continue;
                aliases.computeIfAbsent(words[0], k -> new ArrayList<>()).add(new Alias(words, p));
            }
        }
        aliases.values().forEach(l -> l.sort(Comparator.comparingInt((Alias x) -> x.words().length).reversed()));
    }

    private static String fold(String s) {
        return SearchNormalizer.fold(s);
    }

    public List<DetectedItem> parse(String text) {
        if (text == null || text.isBlank()) return List.of();
        List<Tok> toks = tokenize(text);
        var out = new ArrayList<DetectedItem>();
        var segment = new ArrayList<Item>();
        Pending pending = new Pending();
        boolean negated = false;
        for (int i = 0; i < toks.size(); i++) {
            Tok t = toks.get(i);
            switch (t.kind()) {
                case SEP -> {
                    flush(text, segment, pending, negated, out);
                    segment.clear();
                    pending = new Pending();
                    negated = false;
                }
                case CONJ -> {
                    boolean additive = i + 1 < toks.size() && toks.get(i + 1).kind() == Kind.FRACTION
                            && (pending.hasQuantity() || lastLacksOnlyFraction(segment));
                    if (additive) {
                        if (!pending.hasQuantity()) pending = segment.getLast().reopen();
                        pending.nextFractionAdds = true;
                    } else {
                        flush(text, segment, pending, negated, out);
                        segment.clear();
                        pending = new Pending();
                        negated = false;
                    }
                }
                case NEG -> negated = true;
                case CURRENCY -> pending = new Pending(); // "250 millimes" is a price: never a quantity
                case NUM -> {
                    if (pending.number != null || pending.unit != null) {
                        if (!segment.isEmpty() && segment.getLast().pending == null && pending.unknownEnd < 0) {
                            segment.getLast().pending = pending;
                            pending = new Pending();
                        } else {
                            pending.ambiguous = true;
                        }
                    }
                    pending.add(t);
                    if (t.value() == null) pending.ambiguous = true;
                    else if (pending.number == null) pending.number = t.value();
                }
                case FRACTION -> {
                    pending.add(t);
                    pending.addFraction(t.value());
                }
                case UNIT -> {
                    if (pending.unit != null && !pending.unit.equals(t.unit())) pending.ambiguous = true;
                    pending.add(t);
                    pending.unit = t.unit();
                }
                case WORD -> {
                    Alias match = match(toks, i);
                    if (match != null) {
                        int last = i + match.words().length - 1;
                        segment.add(new Item(match.product(), pending.isEmpty() ? null : pending,
                                pending.isEmpty() ? t.start() : pending.start, toks.get(last).end()));
                        pending = new Pending();
                        i = last;
                    } else if (!pending.isEmpty()) {
                        pending.unknownEnd = t.end();
                    }
                }
            }
        }
        flush(text, segment, pending, negated, out);
        return out;
    }

    private static boolean lastLacksOnlyFraction(List<Item> segment) {
        return !segment.isEmpty() && segment.getLast().pending != null && segment.getLast().pending.unit != null;
    }

    private Alias match(List<Tok> toks, int i) {
        List<Alias> candidates = aliases.get(toks.get(i).text());
        if (candidates == null) return null;
        for (Alias a : candidates) {
            if (i + a.words().length > toks.size()) continue;
            boolean ok = true;
            for (int k = 0; k < a.words().length && ok; k++) {
                Tok t = toks.get(i + k);
                ok = t.kind() != Kind.SEP && a.words()[k].equals(t.text());
            }
            if (ok) return a;
        }
        return null;
    }

    private void flush(String text, List<Item> segment, Pending pending, boolean negated, List<DetectedItem> out) {
        if (negated) return; // "bla hlib", "pas de lait": nothing was bought
        if (!pending.isEmpty() && pending.hasQuantity()) {
            Item last = segment.isEmpty() ? null : segment.getLast();
            if (last != null && last.pending == null && pending.unknownEnd < 0) {
                last.pending = pending;
                last.end = Math.max(last.end, pending.end);
            } else {
                segment.add(new Item(null, pending, pending.start, Math.max(pending.end, pending.unknownEnd)));
            }
        }
        for (Item it : segment) out.add(it.toDetected(text));
    }

    /** Quantity words collected before (or after) a product. */
    private static final class Pending {
        int start = -1;
        int end = -1;
        int unknownEnd = -1;
        BigDecimal number;
        BigDecimal fraction;
        String unit;
        boolean nextFractionAdds;
        boolean ambiguous;

        void add(Tok t) {
            if (start < 0) start = t.start();
            end = Math.max(end, t.end());
        }

        void addFraction(BigDecimal f) {
            if (nextFractionAdds) {
                BigDecimal base = number != null ? number : unit != null ? BigDecimal.ONE : null;
                if (base == null) ambiguous = true;
                else number = base.add(fraction == null ? f : fraction.add(f));
                fraction = null;
                nextFractionAdds = false;
            } else if (number == null && fraction == null) {
                fraction = f;
            } else {
                ambiguous = true;
            }
        }

        boolean isEmpty() {
            return start < 0;
        }

        boolean hasQuantity() {
            return number != null || fraction != null || unit != null;
        }

        BigDecimal quantity() {
            if (ambiguous) return null;
            if (number != null) return number;
            if (fraction != null) return fraction;
            return unit != null ? BigDecimal.ONE : null; // "litre hlib" = one litre
        }
    }

    private static final class Item {
        final Lexicon.Product product;
        Pending pending;
        final int start;
        int end;

        Item(Lexicon.Product product, Pending pending, int start, int end) {
            this.product = product;
            this.pending = pending;
            this.start = start;
            this.end = end;
        }

        Pending reopen() {
            Pending p = pending;
            pending = null;
            return p;
        }

        DetectedItem toDetected(String text) {
            BigDecimal q = pending == null ? null : pending.quantity();
            if (q != null) q = q.stripTrailingZeros();
            // More than 3 decimals or out of range: keep it for the merchant to fix, never round.
            if (q != null && (q.signum() <= 0 || q.compareTo(MAX_QUANTITY) > 0 || q.scale() > 3)) q = null;
            if (q != null && q.scale() < 0) q = q.setScale(0);
            String unit = pending == null || pending.ambiguous ? null : pending.unit;
            boolean unitOk = unit == null || product == null || product.units().isEmpty() || product.units().contains(unit);
            boolean review = product == null || q == null || !unitOk || pending.ambiguous;
            int from = Math.min(start, pending == null || pending.isEmpty() ? start : pending.start);
            int to = Math.max(end, pending == null ? end : pending.end);
            return new DetectedItem(from, to, text.substring(from, to), product == null ? null : product.id(),
                    product == null ? null : product.fr(), product == null ? null : product.ar(),
                    q,
                    unit, review);
        }
    }

    private List<Tok> tokenize(String text) {
        var toks = new ArrayList<Tok>();
        Matcher m = TOKEN.matcher(text);
        int prevEnd = 0;
        while (m.find()) {
            if (HARD_SEPARATOR.matcher(text.substring(prevEnd, m.start())).find() && !toks.isEmpty()) {
                toks.add(new Tok(Kind.SEP, prevEnd, m.start(), "", null, null));
            }
            prevEnd = m.end();
            classify(m.group(), m.start(), toks);
        }
        return toks;
    }

    private void classify(String raw, int start, List<Tok> out) {
        int end = start + raw.length();
        String digits = asciiDigits(raw);
        if (NUMBER.matcher(digits).matches()) {
            out.add(new Tok(Kind.NUM, start, end, digits, new BigDecimal(digits), null));
            return;
        }
        Matcher ratio = RATIO.matcher(digits);
        if (ratio.matches()) {
            BigDecimal den = new BigDecimal(ratio.group(2));
            if (den.signum() == 0) {
                out.add(new Tok(Kind.WORD, start, end, digits, null, null));
                return;
            }
            BigDecimal v;
            try {
                v = new BigDecimal(ratio.group(1)).divide(den);
            } catch (ArithmeticException inexact) { // 1/3: no exact quantity, flag for review
                out.add(new Tok(Kind.NUM, start, end, digits, null, null));
                return;
            }
            out.add(new Tok(Kind.FRACTION, start, end, digits, v, null));
            return;
        }
        Matcher glued = GLUED.matcher(digits);
        if (glued.matches() && units.containsKey(fold(glued.group(2)))) { // "2kg", "2كيلو"
            int cut = start + glued.group(1).length();
            out.add(new Tok(Kind.NUM, start, cut, glued.group(1), new BigDecimal(glued.group(1)), null));
            out.add(new Tok(Kind.UNIT, cut, end, fold(glued.group(2)), null, units.get(fold(glued.group(2)))));
            return;
        }
        String w = fold(raw);
        Kind k = kindOf(w);
        if (k == Kind.WORD) {
            // Arabic clitics: "وثلاثة" = "و" + "ثلاثة", "الطماطم" = "طماطم".
            for (String prefix : new String[] {"وال", "و", "ال"}) {
                if (w.length() > prefix.length() + 1 && w.startsWith(prefix)) {
                    String rest = w.substring(prefix.length());
                    if (kindOf(rest) != Kind.WORD || aliases.containsKey(rest)) {
                        int cut = start + Math.min(prefix.length(), raw.length());
                        if (prefix.startsWith("و")) out.add(new Tok(Kind.CONJ, start, start + 1, "و", null, null));
                        add(rest, cut, end, out);
                        return;
                    }
                }
            }
        }
        add(w, start, end, out);
    }

    private void add(String w, int start, int end, List<Tok> out) {
        Kind k = kindOf(w);
        out.add(new Tok(k, start, end, w, switch (k) {
            case NUM -> numbers.get(w);
            case FRACTION -> fractions.get(w);
            default -> null;
        }, k == Kind.UNIT ? units.get(w) : null));
    }

    private Kind kindOf(String w) {
        if (numbers.containsKey(w)) return Kind.NUM;
        if (fractions.containsKey(w)) return Kind.FRACTION;
        if (units.containsKey(w)) return Kind.UNIT;
        if (conjunctions.contains(w)) return Kind.CONJ;
        if (currencies.contains(w)) return Kind.CURRENCY;
        if (negations.contains(w) || isVerbNegation(w)) return Kind.NEG;
        return Kind.WORD;
    }

    /** Tunisian "ma…ch" negation: "makhdhech", "ماخذاش", or a lone "ma"/"ما". */
    private static boolean isVerbNegation(String w) {
        if (w.equals("ma") || w.equals("ما")) return true;
        return (w.length() >= 5 && w.startsWith("ma") && w.endsWith("ch"))
                || (w.length() >= 4 && w.startsWith("ما") && w.endsWith("ش"));
    }

    private static String asciiDigits(String s) {
        StringBuilder b = new StringBuilder(s.length());
        for (char c : s.toCharArray()) {
            if (c >= '٠' && c <= '٩') b.append((char) ('0' + (c - '٠')));
            else if (c >= '۰' && c <= '۹') b.append((char) ('0' + (c - '۰')));
            else if (c == '٫' || c == ',') b.append('.');
            else b.append(c);
        }
        return b.toString();
    }
}
