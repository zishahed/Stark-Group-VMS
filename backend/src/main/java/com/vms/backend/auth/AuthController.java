package com.vms.backend.auth;

import jakarta.validation.Valid;
import java.time.Duration;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseCookie;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.CookieValue;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {
    private static final String REFRESH_COOKIE = "VMS_REFRESH";

    private final AuthService service;
    private final long refreshTtlDays;
    private final boolean secureCookie;

    public AuthController(
            AuthService service,
            @Value("${vms.auth.refresh-ttl-days}") long refreshTtlDays,
            @Value("${vms.auth.refresh-cookie-secure}") boolean secureCookie) {
        this.service = service;
        this.refreshTtlDays = refreshTtlDays;
        this.secureCookie = secureCookie;
    }

    @PostMapping("/register")
    public ResponseEntity<AuthResponse> register(@Valid @RequestBody RegisterRequest request) {
        return withRefreshCookie(
            HttpStatus.CREATED,
            service.register(request)
        );
    }

    @PostMapping("/login")
    public ResponseEntity<AuthResponse> login(@Valid @RequestBody LoginRequest request) {
        return withRefreshCookie(HttpStatus.OK, service.login(request));
    }

    @PostMapping(value = "/refresh", consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<AuthResponse> refresh(
            @CookieValue(name = REFRESH_COOKIE, required = false)
                String refreshToken) {
        return withRefreshCookie(HttpStatus.OK, service.refresh(refreshToken));
    }

    @PostMapping(value = "/logout", consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<Void> logout(
            @CookieValue(name = REFRESH_COOKIE, required = false)
                String refreshToken) {
        service.logout(refreshToken);
        return ResponseEntity.noContent()
            .header(HttpHeaders.SET_COOKIE, refreshCookie("", Duration.ZERO).toString())
            .build();
    }

    private ResponseEntity<AuthResponse> withRefreshCookie(
            HttpStatus status,
            AuthTokenPair tokenPair) {
        return ResponseEntity.status(status)
            .header(
                HttpHeaders.SET_COOKIE,
                refreshCookie(
                    tokenPair.refreshToken(),
                    Duration.ofDays(refreshTtlDays)
                ).toString()
            )
            .body(tokenPair.response());
    }

    private ResponseCookie refreshCookie(String value, Duration maxAge) {
        return ResponseCookie.from(REFRESH_COOKIE, value)
            .httpOnly(true)
            .secure(secureCookie)
            .sameSite(secureCookie ? "None" : "Lax")
            .path("/api/v1/auth")
            .maxAge(maxAge)
            .build();
    }
}
