package com.vms.backend;

import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.assertEquals;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Instant;
import java.util.UUID;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.core.env.Environment;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;

@SpringBootTest(
    webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
    properties = {
        "spring.datasource.url=jdbc:h2:mem:backend-test;MODE=PostgreSQL;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=create-drop",
        "JWT_SECRET=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
    }
)
class BackendApplicationTests {
    @Autowired
    private Environment environment;

    @Autowired
    private JwtEncoder jwtEncoder;

    @LocalServerPort
    private int port;

	@Test
	void contextLoads() {
	}

    @Test
    void refreshPreflightAllowsCredentialedBrowserRequests() throws Exception {
        var request = HttpRequest.newBuilder(URI.create(
                "http://localhost:" + port + "/api/v1/auth/refresh"))
            .header("Origin", "http://localhost:3000")
            .header("Access-Control-Request-Method", "POST")
            .header("Access-Control-Request-Headers", "content-type")
            .method("OPTIONS", HttpRequest.BodyPublishers.noBody())
            .build();
        var response = HttpClient.newHttpClient().send(
            request, HttpResponse.BodyHandlers.discarding());

        assertEquals(200, response.statusCode());
        assertEquals(
            "http://localhost:3000",
            response.headers().firstValue("Access-Control-Allow-Origin")
                .orElse(null));
        assertEquals(
            "true",
            response.headers().firstValue("Access-Control-Allow-Credentials")
                .orElse(null));
    }

    @Test
    void consolidatedDashboardSummaryEndpointIsRegisteredAndAuthenticated()
            throws Exception {
        Instant now = Instant.now();
        String token = jwtEncoder.encode(JwtEncoderParameters.from(
            JwsHeader.with(MacAlgorithm.HS256).build(),
            JwtClaimsSet.builder()
                .issuer("vms-api")
                .subject(UUID.randomUUID().toString())
                .issuedAt(now)
                .expiresAt(now.plusSeconds(60))
                .build()
        )).getTokenValue();

        var request = HttpRequest.newBuilder(URI.create(
                "http://localhost:" + port + "/api/v1/dashboard/summary"))
            .header("Authorization", "Bearer " + token)
            .GET()
            .build();
        var response = HttpClient.newHttpClient().send(
            request, HttpResponse.BodyHandlers.ofString());

        assertEquals(200, response.statusCode(), response.body());
        assertTrue(response.body().contains("\"vehicles\""));
        assertTrue(response.body().contains("\"drivers\""));
        assertTrue(response.body().contains("\"documents\""));
        assertTrue(response.body().contains("\"maintenance\""));
    }

    @Test
    void configuredDatabaseUrlUsesJdbcScheme() {
        String databaseUrl = environment.getProperty("DB_URL");
        if (databaseUrl != null && !databaseUrl.isBlank()) {
            assertTrue(databaseUrl.startsWith("jdbc:"), "DB_URL must use JDBC format");
        }
    }
}
