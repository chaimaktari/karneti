package tn.karneti;

import io.zonky.test.db.postgres.embedded.EmbeddedPostgres;
import java.io.IOException;
import javax.sql.DataSource;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Condition;
import org.springframework.context.annotation.Conditional;
import org.springframework.context.annotation.ConditionContext;
import org.springframework.core.type.AnnotatedTypeMetadata;
import org.testcontainers.DockerClientFactory;
import org.testcontainers.postgresql.PostgreSQLContainer;
import org.testcontainers.utility.DockerImageName;

/**
 * Real PostgreSQL 17 for tests: Testcontainers when Docker is available (CI, target setup),
 * otherwise an embedded PostgreSQL 17 binary so the suite still runs on a Docker-less host.
 */
@TestConfiguration(proxyBeanMethods = false)
public class TestcontainersConfiguration {

    @Bean
    @ServiceConnection
    @Conditional(DockerAvailable.class)
    PostgreSQLContainer postgresContainer() {
        return new PostgreSQLContainer(DockerImageName.parse("postgres:17-alpine"));
    }

    @Bean
    @Conditional(DockerMissing.class)
    DataSource embeddedPostgres() throws IOException {
        return Embedded.get().getPostgresDatabase();
    }

    static final class Embedded {
        private static EmbeddedPostgres instance;

        static synchronized EmbeddedPostgres get() throws IOException {
            if (instance == null) {
                instance = EmbeddedPostgres.builder().start();
                Runtime.getRuntime().addShutdownHook(new Thread(() -> {
                    try { instance.close(); } catch (IOException ignored) { }
                }));
            }
            return instance;
        }
    }

    static boolean docker() {
        try {
            return DockerClientFactory.instance().isDockerAvailable();
        } catch (Throwable t) {
            return false;
        }
    }

    static final class DockerAvailable implements Condition {
        @Override
        public boolean matches(ConditionContext c, AnnotatedTypeMetadata m) { return docker(); }
    }

    static final class DockerMissing implements Condition {
        @Override
        public boolean matches(ConditionContext c, AnnotatedTypeMetadata m) { return !docker(); }
    }
}
