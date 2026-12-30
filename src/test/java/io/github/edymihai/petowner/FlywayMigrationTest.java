package io.github.edymihai.petowner;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;

// Proves that Flyway applied the migrations: the tables exist once the application has started.
@SpringBootTest
class FlywayMigrationTest {

    private static final String TABLE_NAMES_SQL = """
        SELECT table_name
        FROM information_schema.tables
        WHERE table_schema = 'public'
            AND table_type = 'BASE TABLE'
        """;

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @Test
    void migrationsCreateTheTables() {
        List<String> tableNames = jdbcTemplate.queryForList(TABLE_NAMES_SQL, String.class);
        assertThat(tableNames)
                .contains("account", "pet", "ownership", "place", "care_plan", "vet_visit");
    }
}
