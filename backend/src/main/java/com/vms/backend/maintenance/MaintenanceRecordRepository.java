package com.vms.backend.maintenance;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface MaintenanceRecordRepository
        extends JpaRepository<MaintenanceRecord, UUID> {
    @Query("""
        SELECT m FROM MaintenanceRecord m
        JOIN FETCH m.vehicle v
        WHERE v.id = :vehicleId AND v.ownerId = :ownerId
          AND v.deleted = false
        ORDER BY m.serviceDate DESC, m.createdAt DESC
        """)
    List<MaintenanceRecord> findVisibleByVehicleAndOwner(
        @Param("vehicleId") UUID vehicleId,
        @Param("ownerId") UUID ownerId);

    @Query("""
        SELECT m FROM MaintenanceRecord m
        JOIN FETCH m.vehicle v
        WHERE v.ownerId = :ownerId AND v.deleted = false
        ORDER BY m.serviceDate DESC, m.createdAt DESC
        """)
    List<MaintenanceRecord> findVisibleByOwner(
        @Param("ownerId") UUID ownerId);

    @Query("""
        SELECT m FROM MaintenanceRecord m
        JOIN FETCH m.vehicle v
        WHERE m.id = :recordId AND v.ownerId = :ownerId
          AND v.deleted = false
        """)
    Optional<MaintenanceRecord> findVisibleByIdAndOwner(
        @Param("recordId") UUID recordId,
        @Param("ownerId") UUID ownerId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("""
        SELECT m FROM MaintenanceRecord m
        JOIN FETCH m.vehicle v
        WHERE m.id = :recordId AND v.ownerId = :ownerId
          AND v.deleted = false
        """)
    Optional<MaintenanceRecord> findVisibleByIdAndOwnerForUpdate(
        @Param("recordId") UUID recordId,
        @Param("ownerId") UUID ownerId);

    boolean existsByVehicleIdAndMaintenanceStatus(
        UUID vehicleId,
        MaintenanceStatus maintenanceStatus);
}
