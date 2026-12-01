package com.vms.backend;

import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.env.Environment;
import org.springframework.boot.test.context.SpringBootTest;

@SpringBootTest(properties = {
    "spring.datasource.url=jdbc:h2:mem:backend-test;MODE=PostgreSQL;DB_CLOSE_DELAY=-1",
    "spring.datasource.username=sa",
    "spring.datasource.password=",
    "spring.flyway.enabled=false",
    "spring.jpa.hibernate.ddl-auto=create-drop",
    "JWT_SECRET=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
})
class BackendApplicationTests {
    @Autowired
    private Environment environment;

	@Test
	void contextLoads() {
	}

    @Test
    void configuredDatabaseUrlUsesJdbcScheme() {
        String databaseUrl = environment.getProperty("DB_URL");
        if (databaseUrl != null && !databaseUrl.isBlank()) {
            assertTrue(databaseUrl.startsWith("jdbc:"), "DB_URL must use JDBC format");
        }
    }
}
