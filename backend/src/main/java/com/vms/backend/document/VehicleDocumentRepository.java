package com.vms.backend.document;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface VehicleDocumentRepository extends JpaRepository<VehicleDocument, UUID> {
    @Query("""
        SELECT d FROM VehicleDocument d
        JOIN d.vehicle v
        WHERE v.id = :vehicleId AND v.ownerId = :ownerId
          AND v.deleted = false AND d.deleted = false
        ORDER BY d.uploadedAt DESC
        """)
    List<VehicleDocument> findVisibleByVehicleAndOwner(
        @Param("vehicleId") UUID vehicleId,
        @Param("ownerId") UUID ownerId);

    @Query("""
        SELECT d FROM VehicleDocument d
        JOIN d.vehicle v
        WHERE d.id = :documentId AND v.ownerId = :ownerId
          AND v.deleted = false AND d.deleted = false
        """)
    Optional<VehicleDocument> findVisibleByIdAndOwner(
        @Param("documentId") UUID documentId,
        @Param("ownerId") UUID ownerId);

    List<VehicleDocument> findByVehicleIdAndDocumentTypeAndDocumentNameAndCurrentTrueAndDeletedFalse(
        UUID vehicleId,
        DocumentType documentType,
        String documentName);

    @Query("""
        SELECT d FROM VehicleDocument d
        JOIN FETCH d.vehicle v
        WHERE v.ownerId = :ownerId AND v.deleted = false
          AND d.current = true AND d.deleted = false
        """)
    List<VehicleDocument> findCurrentByOwnerId(@Param("ownerId") UUID ownerId);
}
