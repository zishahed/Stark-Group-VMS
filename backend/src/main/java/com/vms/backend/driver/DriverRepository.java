package com.vms.backend.driver;

import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface DriverRepository extends JpaRepository<Driver, UUID> {
    List<Driver> findAllByOwnerIdAndDeletedFalseOrderByFullNameAsc(UUID ownerId);

    Optional<Driver> findByIdAndOwnerIdAndDeletedFalse(UUID id, UUID ownerId);

    boolean existsByOwnerIdAndLicenseNumberIgnoreCaseAndDeletedFalse(
        UUID ownerId,
        String licenseNumber);

    boolean existsByOwnerIdAndLicenseNumberIgnoreCaseAndDeletedFalseAndIdNot(
        UUID ownerId,
        String licenseNumber,
        UUID id);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("""
        SELECT d FROM Driver d
        WHERE d.id = :id AND d.ownerId = :ownerId AND d.deleted = false
        """)
    Optional<Driver> findOwnedForUpdate(
        @Param("id") UUID id,
        @Param("ownerId") UUID ownerId);
}
