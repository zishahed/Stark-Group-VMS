package com.vms.backend.vehicle;

import com.vms.backend.driver.DriverAssignment;
import java.util.Optional;
import java.util.List;
import java.util.UUID;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface VehicleRepository extends JpaRepository<Vehicle, UUID>,
        JpaSpecificationExecutor<Vehicle> {
    boolean existsByNumberPlateAndDeletedFalse(String plate);
    boolean existsByNumberPlateAndDeletedFalseAndIdNot(String plate, UUID id);
    Optional<Vehicle> findByIdAndOwnerIdAndDeletedFalse(UUID id, UUID ownerId);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("""
        SELECT v FROM Vehicle v
        WHERE v.id = :id AND v.ownerId = :ownerId AND v.deleted = false
        """)
    Optional<Vehicle> findOwnedForUpdate(
        @Param("id") UUID id,
        @Param("ownerId") UUID ownerId);
    List<Vehicle> findAllByOwnerIdAndDeletedFalseOrderByVehicleNameAsc(UUID ownerId);
    long countByOwnerIdAndDeletedFalse(UUID ownerId);
    long countByOwnerIdAndDeletedFalseAndStatus(UUID ownerId, VehicleStatus status);

    @Query(value = """
        SELECT COUNT(v.id) AS total,
               COALESCE(SUM(CASE WHEN v.vehicle_status = 'ACTIVE' THEN 1 ELSE 0 END), 0) AS active,
               COALESCE(SUM(CASE WHEN v.vehicle_status = 'MAINTENANCE' THEN 1 ELSE 0 END), 0) AS maintenance,
               COALESCE(SUM(CASE WHEN v.vehicle_status = 'INACTIVE' THEN 1 ELSE 0 END), 0) AS inactive,
               COUNT(a.id) AS assigned,
               COALESCE(SUM(CASE
                   WHEN a.id IS NULL THEN 1
                   ELSE 0
               END), 0) AS unassigned
        FROM vehicles v
        LEFT JOIN driver_assignments a
            ON a.vehicle_id = v.id AND a.ended_at IS NULL
        WHERE v.owner_id = :ownerId AND v.is_deleted = false
        """, nativeQuery = true)
    List<Object[]> dashboardSummary(@Param("ownerId") UUID ownerId);

    @Query("""
        SELECT COUNT(a) FROM DriverAssignment a
        JOIN a.vehicle v
        WHERE v.ownerId = :ownerId AND v.deleted = false
          AND a.endedAt IS NULL
        """)
    long countCurrentAssignmentsByOwner(@Param("ownerId") UUID ownerId);

    @Query("""
        SELECT COUNT(a) FROM DriverAssignment a
        JOIN a.vehicle v
        WHERE v.ownerId = :ownerId AND v.deleted = false
          AND v.status = :status AND a.endedAt IS NULL
        """)
    long countCurrentAssignmentsByOwnerAndStatus(
        @Param("ownerId") UUID ownerId,
        @Param("status") VehicleStatus status);

    @Query("""
        SELECT v FROM Vehicle v
        WHERE v.ownerId = :ownerId AND v.deleted = false
          AND (:q = '' OR lower(v.vehicleName) LIKE lower(concat('%', :q, '%'))
               OR lower(v.numberPlate) LIKE lower(concat('%', :q, '%'))
               OR lower(v.assignedDepot) LIKE lower(concat('%', :q, '%')))
        """)
    Page<Vehicle> search(@Param("ownerId") UUID ownerId, @Param("q") String q, Pageable pageable);
}
