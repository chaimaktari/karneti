package tn.karneti.lexicon;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import tn.karneti.auth.CurrentUser;

/** Vocabulary for the merchant's trade and text extraction. No product CRUD, no prices. */
@RestController
@RequestMapping("/api/v1/lexicon")
public class LexiconController {

    public record ExtractRequest(@NotNull @Size(max = 1000) String text) {}

    private final LexiconService lexicon;

    public LexiconController(LexiconService lexicon) {
        this.lexicon = lexicon;
    }

    @GetMapping
    LexiconService.Snapshot get(@RequestParam(required = false) Integer since) {
        return lexicon.snapshot(lexicon.tradeOf(CurrentUser.get().businessId()), since);
    }

    @PostMapping("/extract")
    LexiconService.Extraction extract(@Valid @RequestBody ExtractRequest r) {
        return lexicon.extract(lexicon.tradeOf(CurrentUser.get().businessId()), r.text());
    }
}
