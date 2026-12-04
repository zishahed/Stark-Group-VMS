package com.vms.backend.document;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface VehicleDocumentRepository extends JpaRepository<VehicleDocument, UUID> {
    @Query(value = """
        SELECT COUNT(d.id) AS total,
               COALESCE(SUM(CASE
                   WHEN d.expiry_date > CURRENT_DATE + 30 THEN 1
                   ELSE 0
               END), 0) AS valid,
               COALESCE(SUM(CASE
                   WHEN d.expiry_date >= CURRENT_DATE
                    AND d.expiry_date <= CURRENT_DATE + 30 THEN 1
                   ELSE 0
               END), 0) AS expiring_soon,
               COALESCE(SUM(CASE
                   WHEN d.expiry_date < CURRENT_DATE THEN 1
                   ELSE 0
               END), 0) AS expired,
               COALESCE(SUM(CASE
                   WHEN d.expiry_date IS NULL THEN 1
                   ELSE 0
               END), 0) AS not_applicable
        FROM vehicle_documents d
        JOIN vehicles v ON v.id = d.vehicle_id
        WHERE v.owner_id = :ownerId
          AND v.is_deleted = false
          AND d.is_current = true
          AND d.is_deleted = false
        """, nativeQuery = true)
    List<Object[]> dashboardSummary(@Param("ownerId") UUID ownerId);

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
