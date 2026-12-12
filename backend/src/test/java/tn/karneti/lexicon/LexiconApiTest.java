package tn.karneti.lexicon;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import tn.karneti.support.ApiTestSupport;

class LexiconApiTest extends ApiTestSupport {

    @Autowired LexiconService lexicon;
    @Autowired JdbcTemplate jdbc;

    Account grocer() throws Exception {
        Account a = merchant();
        call(a, post("/api/v1/onboarding"), Map.of("trade", "GROCERY", "language", "fr")).andExpect(status().isOk());
        return a;
    }

    @Test
    void importIsIdempotentAndUpgradesTheSeed() {
        lexicon.importBundled();
        assertThat(lexicon.importBundled()).isZero();
        assertThat(jdbc.queryForObject("select version from lexicon_entries where id = 'tomato' and trade = 'GROCERY'",
                Integer.class)).isEqualTo(Lexicon.bundled().version());
    }

    @Test
    void snapshotThenDelta() throws Exception {
        Account a = grocer();
        int version = read(call(a, get("/api/v1/lexicon"), null)).get("version").asInt();
        call(a, get("/api/v1/lexicon"), null).andExpect(status().isOk())
                .andExpect(jsonPath("$.trade").value("GROCERY"))
                .andExpect(jsonPath("$.full").value(true))
                .andExpect(jsonPath("$.products[?(@.id == 'tomato')].aliases[0]").value("طماطم"))
                .andExpect(jsonPath("$.units.kg").isArray())
                .andExpect(jsonPath("$.products[0].price").doesNotExist());
        call(a, get("/api/v1/lexicon?since=" + version), null)
                .andExpect(jsonPath("$.full").value(false))
                .andExpect(jsonPath("$.products").isEmpty());

        // A dynamic update (newer version) is served as a delta and used by extraction.
        jdbc.update("""
                insert into lexicon_entries(id, trade, canonical, aliases, units, version)
                values ('chickpeas', 'GROCERY', '{"fr":"Pois chiches","ar":"حمص"}', array['حمص','7ommos','pois chiches'], array['kg'], ?)""",
                version + 1);
        call(a, get("/api/v1/lexicon?since=" + version), null)
                .andExpect(jsonPath("$.version").value(version + 1))
                .andExpect(jsonPath("$.products.length()").value(1))
                .andExpect(jsonPath("$.products[0].id").value("chickpeas"));
        call(a, post("/api/v1/lexicon/extract"), Map.of("text", "kilo 7ommos"))
                .andExpect(jsonPath("$.lexiconVersion").value(version + 1))
                .andExpect(jsonPath("$.items[0].productId").value("chickpeas"));
        jdbc.update("delete from lexicon_entries where id = 'chickpeas'");
    }

    @Test
    void extractionUsesTheMerchantTradeAndNeverReturnsAmounts() throws Exception {
        Account a = grocer();
        call(a, post("/api/v1/lexicon/extract"), Map.of("text", "zouz kilo tmatem, thletha khobz, litre hlib"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items.length()").value(3))
                .andExpect(jsonPath("$.items[0].productId").value("tomato"))
                .andExpect(jsonPath("$.items[0].quantity").value(2))
                .andExpect(jsonPath("$.items[0].unit").value("kg"))
                .andExpect(jsonPath("$.items[0].source").value("zouz kilo tmatem"))
                .andExpect(jsonPath("$.items[1].unit").doesNotExist())
                .andExpect(jsonPath("$.items[2].nameFr").value("Lait"))
                .andExpect(jsonPath("$.items[0].amount").doesNotExist());

        Account produce = merchant();
        call(produce, post("/api/v1/onboarding"), Map.of("trade", "CLOTHING", "language", "fr"));
        call(produce, post("/api/v1/lexicon/extract"), Map.of("text", "zouz kilo tmatem"))
                .andExpect(jsonPath("$.items[0].productId").doesNotExist())
                .andExpect(jsonPath("$.items[0].needsReview").value(true));

        call(a, post("/api/v1/lexicon/extract"), Map.of("text", "x".repeat(1001))).andExpect(status().isBadRequest());
    }
}
