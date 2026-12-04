package com.vms.backend.maintenance;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.when;

import com.vms.backend.vehicle.Vehicle;
import com.vms.backend.vehicle.VehicleRepository;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.oauth2.jwt.Jwt;

@ExtendWith(MockitoExtension.class)
class MaintenanceServiceTest {
    private static final UUID OWNER_ID = UUID.randomUUID();
    private static final UUID VEHICLE_ID = UUID.randomUUID();
    private static final UUID RECORD_ID = UUID.randomUUID();

    @Mock
    private MaintenanceRecordRepository records;

    @Mock
    private VehicleRepository vehicles;

    @Mock
    private MaintenanceRecord record;

    @Mock
    private Vehicle vehicle;

    private MaintenanceService service;
    private Jwt jwt;

    @BeforeEach
    void setUp() {
        service = new MaintenanceService(records, vehicles);
        jwt = Jwt.withTokenValue("test-token")
            .header("alg", "none")
            .subject(OWNER_ID.toString())
            .build();

        when(records.findVisibleByIdAndOwnerForUpdate(RECORD_ID, OWNER_ID))
            .thenReturn(Optional.of(record));
        when(record.getVehicle()).thenReturn(vehicle);
        when(record.getMaintenanceStatus())
            .thenReturn(MaintenanceStatus.IN_PROGRESS);
        when(vehicle.getId()).thenReturn(VEHICLE_ID);
        when(vehicle.getVehicleName()).thenReturn("Fleet van");
        when(vehicle.getNumberPlate()).thenReturn("DHAKA-METRO-CHA-11-1234");
        when(vehicles.findOwnedForUpdate(VEHICLE_ID, OWNER_ID))
            .thenReturn(Optional.of(vehicle));
        when(records.saveAndFlush(record)).thenReturn(record);
    }

    @Test
    void restoresVehicleWhenCancelledRecordWasItsLastActiveMaintenance() {
        when(records.existsByVehicleIdAndMaintenanceStatus(
                VEHICLE_ID, MaintenanceStatus.IN_PROGRESS))
            .thenReturn(false);

        assertDoesNotThrow(() -> service.changeStatus(
            jwt,
            RECORD_ID,
            new ChangeMaintenanceStatusRequest(
                MaintenanceStatus.CANCELLED, null, null)));

        verify(record).cancel();
        verify(vehicle).restoreStatusAfterMaintenance();
        verify(vehicles).saveAndFlush(vehicle);
    }

    @Test
    void leavesVehicleInMaintenanceWhenAnotherRecordIsStillInProgress() {
        when(records.existsByVehicleIdAndMaintenanceStatus(
                VEHICLE_ID, MaintenanceStatus.IN_PROGRESS))
            .thenReturn(true);

        assertDoesNotThrow(() -> service.changeStatus(
            jwt,
            RECORD_ID,
            new ChangeMaintenanceStatusRequest(
                MaintenanceStatus.CANCELLED, null, null)));

        verify(record).cancel();
        verify(vehicle, never()).restoreStatusAfterMaintenance();
        verify(vehicles, never()).saveAndFlush(vehicle);
    }
}
