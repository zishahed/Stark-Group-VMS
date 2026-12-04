package com.vms.backend.auth;

import java.util.Optional;
import java.util.UUID;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface RefreshSessionRepository
        extends JpaRepository<RefreshSession, UUID> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("""
        SELECT refreshSession FROM RefreshSession refreshSession
        JOIN FETCH refreshSession.user
        WHERE refreshSession.tokenHash = :tokenHash
        """)
    Optional<RefreshSession> findByTokenHashForUpdate(
        @Param("tokenHash") String tokenHash
    );
}
