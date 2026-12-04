package com.vms.backend.notification;

import com.vms.backend.document.DocumentType;
import java.time.LocalDate;
import java.util.UUID;

public record VehicleDocumentAlertResponse(
    String id,
    VehicleDocumentAlertType type,
    UUID vehicleId,
    String vehicleName,
    String numberPlate,
    DocumentType documentType,
    String documentName,
    LocalDate expiryDate,
    Long daysUntilExpiry,
    String message
) {}
