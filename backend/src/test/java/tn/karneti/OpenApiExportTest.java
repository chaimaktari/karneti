package tn.karneti;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;

import java.nio.file.Files;
import java.nio.file.Path;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.json.JsonMapper;

/** Regenerates the versioned contract docs/openapi.json on every test run. */
@Import(TestcontainersConfiguration.class)
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
class OpenApiExportTest {

    @Autowired MockMvc mvc;

    @Test
    void exportContract() throws Exception {
        String raw = mvc.perform(get("/v3/api-docs")).andReturn().getResponse().getContentAsString();
        var mapper = JsonMapper.builder().build();
        var tree = mapper.readTree(raw);
        assertThat(tree.get("paths").has("/api/v1/auth/login")).isTrue();
        Files.writeString(Path.of("../docs/openapi.json"), mapper.writerWithDefaultPrettyPrinter().writeValueAsString(tree));
    }
}
