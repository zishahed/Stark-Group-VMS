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
    @Query(value = """
        SELECT COUNT(d.id) AS total,
               COUNT(a.id) AS assigned,
               COALESCE(SUM(CASE
                   WHEN d.driver_status = 'ACTIVE'
                    AND d.license_expiry_date >= CURRENT_DATE
                    AND a.id IS NULL THEN 1
                   ELSE 0
               END), 0) AS available,
               COALESCE(SUM(CASE
                   WHEN d.driver_status = 'ON_LEAVE' THEN 1
                   ELSE 0
               END), 0) AS on_leave
        FROM drivers d
        LEFT JOIN driver_assignments a
            ON a.driver_id = d.id AND a.ended_at IS NULL
           AND EXISTS (
               SELECT 1 FROM vehicles v
               WHERE v.id = a.vehicle_id
                 AND v.owner_id = d.owner_id
                 AND v.is_deleted = false
           )
        WHERE d.owner_id = :ownerId AND d.is_deleted = false
        """, nativeQuery = true)
    List<Object[]> dashboardSummary(@Param("ownerId") UUID ownerId);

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
