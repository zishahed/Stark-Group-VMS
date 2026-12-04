package com.vms.backend.notification;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.when;

import com.vms.backend.document.DocumentType;
import com.vms.backend.document.VehicleDocument;
import com.vms.backend.document.VehicleDocumentRepository;
import com.vms.backend.vehicle.Vehicle;
import com.vms.backend.vehicle.VehicleRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.oauth2.jwt.Jwt;

@ExtendWith(MockitoExtension.class)
class VehicleDocumentAlertServiceTest {
    private static final UUID OWNER_ID = UUID.randomUUID();
    private static final UUID VEHICLE_ID = UUID.randomUUID();

    @Mock
    private VehicleRepository vehicles;

    @Mock
    private VehicleDocumentRepository documents;

    @Mock
    private Vehicle vehicle;

    @Mock
    private VehicleDocument document;

    private VehicleDocumentAlertService service;

    @BeforeEach
    void setUp() {
        service = new VehicleDocumentAlertService(vehicles, documents);
        when(vehicle.getId()).thenReturn(VEHICLE_ID);
        when(vehicle.getVehicleName()).thenReturn("Fleet van");
        when(vehicle.getNumberPlate()).thenReturn("DHAKA-METRO-CHA-11-1234");
        when(vehicles.findAllByOwnerIdAndDeletedFalseOrderByVehicleNameAsc(OWNER_ID))
            .thenReturn(List.of(vehicle));
    }

    @Test
    void listsNearExpiryAndMissingRequiredDocumentsButNotOptionalPermit() {
        when(document.getId()).thenReturn(UUID.randomUUID());
        when(document.getVehicle()).thenReturn(vehicle);
        when(document.getDocumentType()).thenReturn(DocumentType.INSURANCE);
        when(document.getDocumentName()).thenReturn("Insurance certificate");
        when(document.getExpiryDate()).thenReturn(LocalDate.now().plusDays(7));
        when(documents.findCurrentByOwnerId(OWNER_ID)).thenReturn(List.of(document));

        List<VehicleDocumentAlertResponse> alerts = service.list(jwt());

        assertEquals(4, alerts.size());
        assertTrue(alerts.stream().anyMatch(alert ->
            alert.type() == VehicleDocumentAlertType.DOCUMENT_EXPIRING
                && alert.message().contains("expires in 7 days")
        ));
        assertTrue(alerts.stream().anyMatch(alert ->
            alert.type() == VehicleDocumentAlertType.DOCUMENT_MISSING
                && alert.documentType() == DocumentType.REGISTRATION
        ));
        assertFalse(alerts.stream().anyMatch(alert ->
            alert.documentType() == DocumentType.ROUTE_PERMIT
        ));
    }

    @Test
    void includesExpiredDocumentsAsPersistentAlerts() {
        when(document.getId()).thenReturn(UUID.randomUUID());
        when(document.getVehicle()).thenReturn(vehicle);
        when(document.getDocumentType()).thenReturn(DocumentType.TAX_TOKEN);
        when(document.getDocumentName()).thenReturn("Tax token");
        when(document.getExpiryDate()).thenReturn(LocalDate.now().minusDays(1));
        when(documents.findCurrentByOwnerId(OWNER_ID)).thenReturn(List.of(document));

        List<VehicleDocumentAlertResponse> alerts = service.list(jwt());

        assertTrue(alerts.stream().anyMatch(alert ->
            alert.type() == VehicleDocumentAlertType.DOCUMENT_EXPIRED
                && alert.message().contains("expired on")
        ));
        assertFalse(alerts.stream().anyMatch(alert ->
            alert.type() == VehicleDocumentAlertType.DOCUMENT_MISSING
                && alert.documentType() == DocumentType.TAX_TOKEN
        ));
    }

    private static Jwt jwt() {
        return Jwt.withTokenValue("test-token")
            .header("alg", "none")
            .subject(OWNER_ID.toString())
            .build();
    }
}
