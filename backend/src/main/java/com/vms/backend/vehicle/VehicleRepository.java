package com.vms.backend.vehicle;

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

    @Query("""
        SELECT v FROM Vehicle v
        WHERE v.ownerId = :ownerId AND v.deleted = false
          AND (:q = '' OR lower(v.vehicleName) LIKE lower(concat('%', :q, '%'))
               OR lower(v.numberPlate) LIKE lower(concat('%', :q, '%'))
               OR lower(v.assignedDepot) LIKE lower(concat('%', :q, '%')))
        """)
    Page<Vehicle> search(@Param("ownerId") UUID ownerId, @Param("q") String q, Pageable pageable);
}
