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
    @Query(value = """
        SELECT COALESCE(SUM(CASE
                   WHEN m.maintenance_status = 'IN_PROGRESS' THEN 1
                   ELSE 0
               END), 0) AS in_progress,
               COALESCE(SUM(CASE
                   WHEN m.maintenance_status = 'COMPLETED'
                    AND EXTRACT(YEAR FROM m.completed_date) =
                        EXTRACT(YEAR FROM CURRENT_DATE)
                    AND EXTRACT(MONTH FROM m.completed_date) =
                        EXTRACT(MONTH FROM CURRENT_DATE) THEN 1
                   ELSE 0
               END), 0) AS completed_this_month,
               COALESCE(SUM(CASE
                   WHEN m.maintenance_status = 'SCHEDULED' THEN 1
                   ELSE 0
               END), 0) AS scheduled,
               COALESCE(SUM(CASE
                   WHEN m.maintenance_status = 'COMPLETED'
                    AND EXTRACT(YEAR FROM m.completed_date) =
                        EXTRACT(YEAR FROM CURRENT_DATE)
                    AND EXTRACT(MONTH FROM m.completed_date) =
                        EXTRACT(MONTH FROM CURRENT_DATE)
                   THEN COALESCE(m.cost, 0)
                   ELSE 0
               END), 0) AS monthly_cost
        FROM maintenance_records m
        JOIN vehicles v ON v.id = m.vehicle_id
        WHERE v.owner_id = :ownerId AND v.is_deleted = false
        """, nativeQuery = true)
    List<Object[]> dashboardSummary(@Param("ownerId") UUID ownerId);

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
