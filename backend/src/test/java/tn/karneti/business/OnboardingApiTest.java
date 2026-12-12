package tn.karneti.business;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.Map;
import org.junit.jupiter.api.Test;
import tn.karneti.support.ApiTestSupport;

class OnboardingApiTest extends ApiTestSupport {

    @Test
    void onboardingIsIdempotentAndKeepsLimitDisabled() throws Exception {
        Account a = merchant();
        call(a, get("/api/v1/business/settings"), null)
                .andExpect(jsonPath("$.onboardingCompleted").value(false));
        var first = read(call(a, post("/api/v1/onboarding"), Map.of("trade", "PRODUCE", "language", "ar"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.onboardingCompleted").value(true))
                .andExpect(jsonPath("$.trade").value("PRODUCE"))
                .andExpect(jsonPath("$.language").value("ar"))
                .andExpect(jsonPath("$.currency").value("TND"))
                .andExpect(jsonPath("$.limitEnabled").value(false))
                .andExpect(jsonPath("$.limitAmount").value("100.000")));
        call(a, post("/api/v1/onboarding"), Map.of("trade", "PRODUCE", "language", "ar"))
                .andExpect(jsonPath("$.version").value(first.get("version").asLong()));
        // "New device": /auth/me reflects the stored profile.
        call(a, get("/api/v1/auth/me"), null)
                .andExpect(jsonPath("$.onboarded").value(true))
                .andExpect(jsonPath("$.language").value("ar"));
    }

    @Test
    void unknownTradeOrLanguageRejected() throws Exception {
        Account a = merchant();
        call(a, post("/api/v1/onboarding"), Map.of("trade", "BAKERY", "language", "fr"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("UNKNOWN_TRADE"));
        call(a, post("/api/v1/onboarding"), Map.of("trade", "GROCERY", "language", "en"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void eachAccountSeesOnlyItsBusiness() throws Exception {
        Account a = merchant(), b = merchant();
        call(a, post("/api/v1/onboarding"), Map.of("trade", "MECHANIC", "language", "fr"));
        call(b, get("/api/v1/business/settings"), null)
                .andExpect(jsonPath("$.businessId").value(b.businessId()))
                .andExpect(jsonPath("$.onboardingCompleted").value(false));
        mvc.perform(get("/api/v1/business/settings")).andExpect(status().isUnauthorized());
    }
}
