package com.vms.backend.vehicle;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.vms.backend.maintenance.MaintenanceRecordRepository;
import com.vms.backend.maintenance.MaintenanceStatus;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.server.ResponseStatusException;

@ExtendWith(MockitoExtension.class)
class VehicleStatusServiceTest {
    private static final UUID OWNER_ID = UUID.randomUUID();
    private static final UUID VEHICLE_ID = UUID.randomUUID();

    @Mock
    private VehicleRepository vehicles;

    @Mock
    private MaintenanceRecordRepository maintenanceRecords;

    @Mock
    private Vehicle vehicle;

    private VehicleService service;
    private Jwt jwt;

    @BeforeEach
    void setUp() {
        service = new VehicleService(vehicles, maintenanceRecords);
        jwt = Jwt.withTokenValue("test-token")
            .header("alg", "none")
            .subject(OWNER_ID.toString())
            .build();
        when(vehicles.findOwnedForUpdate(VEHICLE_ID, OWNER_ID))
            .thenReturn(Optional.of(vehicle));
        when(maintenanceRecords.existsByVehicleIdAndMaintenanceStatus(
                VEHICLE_ID, MaintenanceStatus.IN_PROGRESS))
            .thenReturn(false);
    }

    @Test
    void changesOperationalStatusWithoutVehicleEditPayload() {
        when(vehicle.getStatus()).thenReturn(VehicleStatus.INACTIVE);
        when(vehicles.saveAndFlush(vehicle)).thenReturn(vehicle);

        VehicleResponse response = service.changeStatus(
            jwt,
            VEHICLE_ID,
            new VehicleStatusRequest(VehicleStatus.INACTIVE));

        assertEquals(VehicleStatus.INACTIVE, response.status());
        verify(vehicle).changeOperationalStatus(VehicleStatus.INACTIVE);
        verify(vehicles).saveAndFlush(vehicle);
    }

    @Test
    void rejectsManualMaintenanceStatusAndProtectsActiveMaintenance() {
        ResponseStatusException manualMaintenance = assertThrows(
            ResponseStatusException.class,
            () -> service.changeStatus(
                jwt,
                VEHICLE_ID,
                new VehicleStatusRequest(VehicleStatus.MAINTENANCE)));
        assertEquals(HttpStatus.BAD_REQUEST, manualMaintenance.getStatusCode());

        when(maintenanceRecords.existsByVehicleIdAndMaintenanceStatus(
                VEHICLE_ID, MaintenanceStatus.IN_PROGRESS))
            .thenReturn(true);
        ResponseStatusException activeMaintenance = assertThrows(
            ResponseStatusException.class,
            () -> service.changeStatus(
                jwt,
                VEHICLE_ID,
                new VehicleStatusRequest(VehicleStatus.INACTIVE)));
        assertEquals(HttpStatus.CONFLICT, activeMaintenance.getStatusCode());

        verify(vehicle, never()).changeOperationalStatus(VehicleStatus.INACTIVE);
        verify(vehicles, never()).saveAndFlush(vehicle);
    }
}
