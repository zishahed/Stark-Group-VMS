package com.vms.backend.document;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

public record VehicleDocumentResponse(
    UUID id,
    UUID vehicleId,
    DocumentType documentType,
    String documentNumber,
    String documentName,
    String originalFilename,
    String contentType,
    long fileSizeBytes,
    LocalDate issueDate,
    LocalDate expiryDate,
    boolean current,
    Instant uploadedAt
) {
    public static VehicleDocumentResponse from(VehicleDocument document) {
        return new VehicleDocumentResponse(
            document.getId(),
            document.getVehicle().getId(),
            document.getDocumentType(),
            document.getDocumentNumber(),
            document.getDocumentName(),
            document.getOriginalFilename(),
            document.getContentType(),
            document.getFileSizeBytes(),
            document.getIssueDate(),
            document.getExpiryDate(),
            document.isCurrent(),
            document.getUploadedAt()
        );
    }
}
