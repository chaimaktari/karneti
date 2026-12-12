package tn.karneti.lexicon;

import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.util.List;
import java.util.Map;
import tools.jackson.databind.json.JsonMapper;

/**
 * Versioned internal vocabulary: products per trade (no prices, never shown as a catalog),
 * units, dialect numerals and fractions. Bundled as JSON; product entries are imported into
 * {@code lexicon_entries} so they can be updated without a release.
 */
public record Lexicon(int version, Map<String, List<String>> units, Map<String, List<String>> numbers,
                      Map<String, List<String>> fractions, List<String> conjunctions, List<String> currencies,
                      List<String> negations,
                      Map<String, List<Product>> trades) {

    public record Product(String id, String fr, String ar, List<String> units, List<String> aliases) {}

    public static final String RESOURCE = "/lexicon/lexicon.json";

    public static Lexicon bundled() {
        try (InputStream in = Lexicon.class.getResourceAsStream(RESOURCE)) {
            if (in == null) throw new IllegalStateException(RESOURCE + " missing");
            return JsonMapper.builder().build().readValue(in, Lexicon.class);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    /** Rules part of the vocabulary as a parser input, with the given products. */
    public LexiconParser parser(List<Product> products) {
        return new LexiconParser(units, numbers, fractions, conjunctions, currencies, negations, products);
    }

}
