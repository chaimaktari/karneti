package tn.karneti.common;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import tn.karneti.support.ApiTestSupport;

/** P16: same protective headers for every client OS; HSTS only over HTTPS. */
class SecurityHeadersTest extends ApiTestSupport {

    @Test
    void apiResponsesCarryProtectiveHeaders() throws Exception {
        Account a = merchant();
        call(a, get("/api/v1/customers").secure(true), null)
                .andExpect(status().isOk())
                .andExpect(header().string("X-Content-Type-Options", "nosniff"))
                .andExpect(header().string("X-Frame-Options", "DENY"))
                .andExpect(header().string("Cache-Control", org.hamcrest.Matchers.containsString("no-store")))
                .andExpect(header().exists("Strict-Transport-Security"));
    }

    @Test
    void unauthenticatedApiIs401NotARedirect() throws Exception {
        mvc.perform(get("/api/v1/customers")).andExpect(status().isUnauthorized())
                .andExpect(header().doesNotExist("Location"));
    }
}
