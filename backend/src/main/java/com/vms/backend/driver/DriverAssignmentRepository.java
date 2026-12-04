package com.vms.backend.driver;

import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface DriverAssignmentRepository
        extends JpaRepository<DriverAssignment, UUID> {
    @Query("""
        SELECT a FROM DriverAssignment a
        JOIN FETCH a.vehicle v
        JOIN FETCH a.driver d
        WHERE v.id = :vehicleId AND v.ownerId = :ownerId
          AND d.ownerId = :ownerId
        ORDER BY a.assignedAt DESC
        """)
    List<DriverAssignment> findByVehicleAndOwner(
        @Param("vehicleId") UUID vehicleId,
        @Param("ownerId") UUID ownerId);

    @Query("""
        SELECT a FROM DriverAssignment a
        JOIN FETCH a.vehicle v
        JOIN FETCH a.driver d
        WHERE d.id = :driverId AND d.ownerId = :ownerId
          AND v.ownerId = :ownerId
        ORDER BY a.assignedAt DESC
        """)
    List<DriverAssignment> findByDriverAndOwner(
        @Param("driverId") UUID driverId,
        @Param("ownerId") UUID ownerId);

    @Query("""
        SELECT a FROM DriverAssignment a
        JOIN FETCH a.vehicle v
        JOIN FETCH a.driver d
        WHERE v.id = :vehicleId AND v.ownerId = :ownerId
          AND d.ownerId = :ownerId AND a.endedAt IS NULL
        """)
    Optional<DriverAssignment> findCurrentByVehicleAndOwner(
        @Param("vehicleId") UUID vehicleId,
        @Param("ownerId") UUID ownerId);

    @Query("""
        SELECT a FROM DriverAssignment a
        JOIN FETCH a.vehicle v
        JOIN FETCH a.driver d
        WHERE d.id = :driverId AND d.ownerId = :ownerId
          AND v.ownerId = :ownerId AND a.endedAt IS NULL
        """)
    Optional<DriverAssignment> findCurrentByDriverAndOwner(
        @Param("driverId") UUID driverId,
        @Param("ownerId") UUID ownerId);

    @Query("""
        SELECT a FROM DriverAssignment a
        JOIN FETCH a.vehicle v
        JOIN FETCH a.driver d
        WHERE d.ownerId = :ownerId AND v.ownerId = :ownerId
          AND d.deleted = false AND v.deleted = false
          AND a.endedAt IS NULL
        """)
    List<DriverAssignment> findCurrentByOwner(@Param("ownerId") UUID ownerId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("""
        SELECT a FROM DriverAssignment a
        JOIN FETCH a.vehicle v
        JOIN FETCH a.driver d
        WHERE a.id = :assignmentId AND d.ownerId = :ownerId
          AND v.ownerId = :ownerId
        """)
    Optional<DriverAssignment> findByIdAndOwnerForUpdate(
        @Param("assignmentId") UUID assignmentId,
        @Param("ownerId") UUID ownerId);

    boolean existsByVehicleIdAndEndedAtIsNull(UUID vehicleId);

    boolean existsByDriverIdAndEndedAtIsNull(UUID driverId);

}
