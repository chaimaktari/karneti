package tn.karneti.lexicon;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.InputStream;
import java.util.List;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;
import tools.jackson.databind.json.JsonMapper;

/** Fixtures are UTF-8 JSON with native Arabic text; extend them with the consented human corpus. */
class LexiconParserTest {

    record Case(String name, String text, List<String> expect) {}

    static final Lexicon LEXICON = Lexicon.bundled();
    static final LexiconParser GROCERY = LEXICON.parser(LEXICON.trades().get("GROCERY"));

    static Stream<Arguments> cases() throws Exception {
        try (InputStream in = LexiconParserTest.class.getResourceAsStream("/lexicon/extraction-cases.json")) {
            Case[] all = JsonMapper.builder().build().readValue(in, Case[].class);
            return Stream.of(all).map(c -> Arguments.of(c.name(), c));
        }
    }

    static String describe(LexiconParser.DetectedItem i) {
        return (i.productId() == null ? "-" : i.productId()) + "|"
                + (i.quantity() == null ? "-" : i.quantity().toPlainString()) + "|"
                + (i.unit() == null ? "-" : i.unit()) + "|"
                + (i.needsReview() ? "review" : "ok");
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("cases")
    void extracts(String name, Case c) {
        assertThat(GROCERY.parse(c.text()).stream().map(LexiconParserTest::describe).toList())
                .as(c.text()).containsExactlyElementsOf(c.expect());
    }

    @Test
    void spansPointIntoTheOriginalText() {
        String text = "zouz kilo tmatem, thletha khobz";
        var items = GROCERY.parse(text);
        assertThat(items).extracting(LexiconParser.DetectedItem::source)
                .containsExactly("zouz kilo tmatem", "thletha khobz");
        assertThat(items.getFirst().nameFr()).isEqualTo("Tomates");
        assertThat(items.getFirst().nameAr()).isEqualTo("طماطم");
    }

    @Test
    void emptyAndBlankTextGiveNothing() {
        assertThat(GROCERY.parse(null)).isEmpty();
        assertThat(GROCERY.parse("   ")).isEmpty();
    }

    @Test
    void everyTradeLoadsAndAliasesAreUniquePerTrade() {
        assertThat(LEXICON.version()).isPositive();
        LEXICON.trades().forEach((trade, products) -> {
            var seen = new java.util.HashMap<String, String>();
            for (var p : products) {
                assertThat(p.units()).as(p.id()).allMatch(LEXICON.units()::containsKey);
                for (String a : p.aliases()) {
                    String prev = seen.put(tn.karneti.customer.SearchNormalizer.fold(a), p.id());
                    assertThat(prev).as(trade + " alias " + a).isNull();
                }
            }
            LEXICON.parser(products).parse("zouz kilo");
        });
    }
}
