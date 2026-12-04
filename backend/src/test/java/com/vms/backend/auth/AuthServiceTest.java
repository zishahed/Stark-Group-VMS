package com.vms.backend.auth;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.vms.backend.user.AppUser;
import com.vms.backend.user.UserRepository;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.web.server.ResponseStatusException;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {
    @Mock
    private UserRepository users;

    @Mock
    private RefreshSessionRepository refreshSessions;

    @Mock
    private PasswordEncoder passwords;

    @Mock
    private JwtEncoder jwtEncoder;

    @Mock
    private AppUser user;

    private AuthService service;

    @BeforeEach
    void setUp() {
        service = new AuthService(
            users,
            refreshSessions,
            passwords,
            jwtEncoder,
            "vms-api",
            15,
            7
        );
    }

    @Test
    void refreshRevokesOldTokenAndIssuesSevenDaySession() {
        UUID userId = UUID.randomUUID();
        when(user.getId()).thenReturn(userId);
        when(user.getFullName()).thenReturn("Fleet Manager");
        when(user.getEmail()).thenReturn("manager@example.com");
        Instant now = Instant.now();
        when(jwtEncoder.encode(any(JwtEncoderParameters.class))).thenReturn(
            Jwt.withTokenValue("test-access-token")
                .header("alg", "none")
                .subject(userId.toString())
                .issuedAt(now)
                .expiresAt(now.plusSeconds(900))
                .build()
        );
        String oldToken = "old-refresh-token";
        RefreshSession oldSession = new RefreshSession(
            user,
            "stored-hash",
            Instant.now().plusSeconds(60)
        );
        when(refreshSessions.findByTokenHashForUpdate(any()))
            .thenReturn(Optional.of(oldSession));
        Instant beforeRefresh = Instant.now();

        AuthTokenPair result = service.refresh(oldToken);

        assertEquals("test-access-token", result.response().accessToken());
        assertEquals(900, result.response().expiresInSeconds());
        assertNotEquals(oldToken, result.refreshToken());
        assertTrue(oldSession.getRevokedAt() != null);

        ArgumentCaptor<RefreshSession> savedSession =
            ArgumentCaptor.forClass(RefreshSession.class);
        verify(refreshSessions).save(savedSession.capture());
        assertTrue(
            savedSession.getValue().getExpiresAt()
                .isAfter(beforeRefresh.plusSeconds(6 * 24 * 60 * 60))
        );
        assertTrue(
            savedSession.getValue().getExpiresAt()
                .isBefore(beforeRefresh.plusSeconds(8 * 24 * 60 * 60))
        );
    }

    @Test
    void refreshRejectsUnknownToken() {
        when(refreshSessions.findByTokenHashForUpdate(any()))
            .thenReturn(Optional.empty());

        ResponseStatusException error = assertThrows(
            ResponseStatusException.class,
            () -> service.refresh("invalid")
        );

        assertEquals(401, error.getStatusCode().value());
    }
}
