package tn.karneti.customer;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

/** Same vectors as app/test/core/search_test.dart. */
class SearchNormalizerTest {

    @ParameterizedTest
    @CsvSource({
        "Éloïse, eloise",
        "  AHMED   Ben  ,ahmed ben",
        "أحمد, احمد",
        "فاطمة, فاطمه",
        "مُحَمَّد, محمد",
        "٢٠١٢٣, 20123",
    })
    void fold(String in, String out) {
        assertThat(SearchNormalizer.fold(in)).isEqualTo(out);
    }

    @ParameterizedTest
    @CsvSource({
        "Mohamed, محمد",
        "Mo7amed, محمد",
        "Ahmed, أحمد",
        "Chaima, شيماء",
        "Salah, صالح",
        "Hamza, حمزة",
    })
    void latinArabizyAndArabicShareASkeleton(String latin, String arabic) {
        assertThat(SearchNormalizer.skeleton(SearchNormalizer.fold(latin)))
                .isEqualTo(SearchNormalizer.skeleton(SearchNormalizer.fold(arabic)));
    }
}
