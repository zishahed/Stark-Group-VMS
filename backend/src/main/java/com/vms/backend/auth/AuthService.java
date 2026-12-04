package com.vms.backend.auth;

import com.vms.backend.user.AppUser;
import com.vms.backend.user.UserRepository;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Base64;
import java.util.Locale;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class AuthService {
    private final UserRepository users;
    private final RefreshSessionRepository refreshSessions;
    private final PasswordEncoder passwords;
    private final JwtEncoder jwtEncoder;
    private final String issuer;
    private final long ttlMinutes;
    private final long refreshTtlDays;
    private final SecureRandom secureRandom = new SecureRandom();

    public AuthService(
                       UserRepository users,
                       RefreshSessionRepository refreshSessions,
                       PasswordEncoder passwords,
                       JwtEncoder jwtEncoder,
                       @Value("${vms.jwt.issuer}") String issuer,
                       @Value("${vms.jwt.ttl-minutes}") long ttlMinutes,
                       @Value("${vms.auth.refresh-ttl-days}") long refreshTtlDays) {
        this.users = users;
        this.refreshSessions = refreshSessions;
        this.passwords = passwords;
        this.jwtEncoder = jwtEncoder;
        this.issuer = issuer;
        this.ttlMinutes = ttlMinutes;
        this.refreshTtlDays = refreshTtlDays;
    }

    @Transactional
    public AuthTokenPair register(RegisterRequest request) {
        var email = normalizeEmail(request.email());
        if (users.existsByEmail(email)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email is already registered");
        }
        var user = users.saveAndFlush(new AppUser(
            request.fullName().trim(), email, passwords.encode(request.password())));
        return issueToken(user);
    }

    @Transactional
    public AuthTokenPair login(LoginRequest request) {
        var email = normalizeEmail(request.email());
        var user = users.findByEmail(email).orElse(null);
        if (user == null || !passwords.matches(request.password(), user.getPasswordHash())) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid email or password");
        }
        return issueToken(user);
    }

    @Transactional
    public AuthTokenPair refresh(String rawRefreshToken) {
        if (rawRefreshToken == null || rawRefreshToken.isBlank()) {
            throw invalidRefreshToken();
        }
        RefreshSession session = refreshSessions
            .findByTokenHashForUpdate(hashToken(rawRefreshToken))
            .orElseThrow(AuthService::invalidRefreshToken);
        Instant now = Instant.now();
        if (!session.isActiveAt(now)) {
            throw invalidRefreshToken();
        }
        session.revoke(now);
        return issueToken(session.getUser());
    }

    @Transactional
    public void logout(String rawRefreshToken) {
        if (rawRefreshToken == null || rawRefreshToken.isBlank()) return;
        refreshSessions.findByTokenHashForUpdate(hashToken(rawRefreshToken))
            .ifPresent(session -> session.revoke(Instant.now()));
    }

    private static String normalizeEmail(String raw) {
        return raw.trim().toLowerCase(Locale.ROOT);
    }

    private AuthTokenPair issueToken(AppUser user) {
        Instant now = Instant.now();
        Instant expiry = now.plus(ttlMinutes, ChronoUnit.MINUTES);
        var claims = JwtClaimsSet.builder()
            .issuer(issuer)
            .subject(user.getId().toString())
            .issuedAt(now)
            .expiresAt(expiry)
            .claim("name", user.getFullName())
            .build();
        var header = JwsHeader.with(MacAlgorithm.HS256).build();
        String accessToken = jwtEncoder
            .encode(JwtEncoderParameters.from(header, claims))
            .getTokenValue();
        byte[] random = new byte[32];
        secureRandom.nextBytes(random);
        String refreshToken = Base64.getUrlEncoder()
            .withoutPadding()
            .encodeToString(random);
        refreshSessions.save(new RefreshSession(
            user,
            hashToken(refreshToken),
            now.plus(Duration.ofDays(refreshTtlDays))
        ));
        return new AuthTokenPair(
            new AuthResponse(
                accessToken,
                "Bearer",
                ttlMinutes * 60,
                user.getFullName(),
                user.getEmail()
            ),
            refreshToken
        );
    }

    private static String hashToken(String token) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256")
                .digest(token.getBytes(StandardCharsets.UTF_8));
            return Base64.getUrlEncoder().withoutPadding().encodeToString(digest);
        } catch (NoSuchAlgorithmException error) {
            throw new IllegalStateException("SHA-256 is unavailable", error);
        }
    }

    private static ResponseStatusException invalidRefreshToken() {
        return new ResponseStatusException(
            HttpStatus.UNAUTHORIZED,
            "Refresh session is invalid or expired"
        );
    }
}
