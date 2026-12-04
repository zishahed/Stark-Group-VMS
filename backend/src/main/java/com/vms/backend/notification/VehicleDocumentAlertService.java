package com.vms.backend.notification;

import com.vms.backend.document.DocumentType;
import com.vms.backend.document.VehicleDocument;
import com.vms.backend.document.VehicleDocumentRepository;
import com.vms.backend.vehicle.Vehicle;
import com.vms.backend.vehicle.VehicleRepository;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.EnumSet;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class VehicleDocumentAlertService {
    private static final long EXPIRY_WARNING_DAYS = 30;
    private static final EnumSet<DocumentType> REQUIRED_DOCUMENTS = EnumSet.of(
        DocumentType.REGISTRATION,
        DocumentType.INSURANCE,
        DocumentType.TAX_TOKEN,
        DocumentType.FITNESS_CERTIFICATE
    );

    private final VehicleRepository vehicles;
    private final VehicleDocumentRepository documents;

    public VehicleDocumentAlertService(
            VehicleRepository vehicles,
            VehicleDocumentRepository documents) {
        this.vehicles = vehicles;
        this.documents = documents;
    }

    @Transactional(readOnly = true)
    public List<VehicleDocumentAlertResponse> list(Jwt jwt) {
        UUID ownerId = UUID.fromString(jwt.getSubject());
        List<Vehicle> ownedVehicles =
            vehicles.findAllByOwnerIdAndDeletedFalseOrderByVehicleNameAsc(ownerId);
        Map<UUID, List<VehicleDocument>> documentsByVehicle =
            documents.findCurrentByOwnerId(ownerId).stream()
                .collect(Collectors.groupingBy(
                    document -> document.getVehicle().getId()
                ));
        LocalDate today = LocalDate.now();
        LocalDate warningThreshold = today.plusDays(EXPIRY_WARNING_DAYS);
        List<VehicleDocumentAlertResponse> alerts = new ArrayList<>();

        for (Vehicle vehicle : ownedVehicles) {
            List<VehicleDocument> currentDocuments =
                documentsByVehicle.getOrDefault(vehicle.getId(), List.of());
            EnumSet<DocumentType> presentTypes = EnumSet.noneOf(DocumentType.class);
            for (VehicleDocument document : currentDocuments) {
                presentTypes.add(document.getDocumentType());
                LocalDate expiryDate = document.getExpiryDate();
                if (expiryDate == null || expiryDate.isAfter(warningThreshold)) {
                    continue;
                }

                long daysUntilExpiry = java.time.temporal.ChronoUnit.DAYS.between(
                    today,
                    expiryDate
                );
                boolean expired = expiryDate.isBefore(today);
                VehicleDocumentAlertType alertType = expired
                    ? VehicleDocumentAlertType.DOCUMENT_EXPIRED
                    : VehicleDocumentAlertType.DOCUMENT_EXPIRING;
                String message = expired
                    ? "%s for %s (%s) expired on %s.".formatted(
                        document.getDocumentName(),
                        vehicle.getVehicleName(),
                        vehicle.getNumberPlate(),
                        expiryDate
                    )
                    : "%s for %s (%s) %s.".formatted(
                        document.getDocumentName(),
                        vehicle.getVehicleName(),
                        vehicle.getNumberPlate(),
                        expiryMessage(daysUntilExpiry)
                    );

                alerts.add(new VehicleDocumentAlertResponse(
                    "expiry:%s".formatted(document.getId()),
                    alertType,
                    vehicle.getId(),
                    vehicle.getVehicleName(),
                    vehicle.getNumberPlate(),
                    document.getDocumentType(),
                    document.getDocumentName(),
                    expiryDate,
                    daysUntilExpiry,
                    message
                ));
            }

            for (DocumentType requiredType : REQUIRED_DOCUMENTS) {
                if (presentTypes.contains(requiredType)) continue;
                String documentName = displayName(requiredType);
                alerts.add(new VehicleDocumentAlertResponse(
                    "missing:%s:%s".formatted(vehicle.getId(), requiredType),
                    VehicleDocumentAlertType.DOCUMENT_MISSING,
                    vehicle.getId(),
                    vehicle.getVehicleName(),
                    vehicle.getNumberPlate(),
                    requiredType,
                    documentName,
                    null,
                    null,
                    "%s has not been uploaded for %s (%s).".formatted(
                        documentName,
                        vehicle.getVehicleName(),
                        vehicle.getNumberPlate()
                    )
                ));
            }
        }

        return alerts.stream()
            .sorted(Comparator
                .comparingInt((VehicleDocumentAlertResponse alert) ->
                    alertOrder(alert.type()))
                .thenComparing(VehicleDocumentAlertResponse::vehicleName)
                .thenComparing(alert -> alert.documentType().name())
                .thenComparing(
                    VehicleDocumentAlertResponse::expiryDate,
                    Comparator.nullsLast(Comparator.naturalOrder())
                ))
            .toList();
    }

    private static String expiryMessage(long days) {
        if (days == 0) return "expires today";
        if (days == 1) return "expires tomorrow";
        return "expires in %d days".formatted(days);
    }

    private static String displayName(DocumentType type) {
        return switch (type) {
            case REGISTRATION -> "Registration certificate";
            case TAX_TOKEN -> "Tax token";
            case INSURANCE -> "Insurance certificate";
            case FITNESS_CERTIFICATE -> "Fitness certificate";
            case ROUTE_PERMIT -> "Route permit";
            case OTHER -> "Other document";
        };
    }

    private static int alertOrder(VehicleDocumentAlertType type) {
        return switch (type) {
            case DOCUMENT_EXPIRED -> 0;
            case DOCUMENT_MISSING -> 1;
            case DOCUMENT_EXPIRING -> 2;
        };
    }
}
