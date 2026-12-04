package com.vms.backend.vehicle;

import static org.junit.jupiter.api.Assertions.assertEquals;

import com.vms.backend.dashboard.DashboardSummaryResponse;
import com.vms.backend.dashboard.DashboardSummaryService;
import com.vms.backend.document.DocumentType;
import com.vms.backend.document.VehicleDocument;
import com.vms.backend.document.VehicleDocumentRepository;
import com.vms.backend.driver.Driver;
import com.vms.backend.driver.DriverAssignment;
import com.vms.backend.driver.DriverRepository;
import com.vms.backend.driver.DriverAssignmentRepository;
import com.vms.backend.driver.DriverRequest;
import com.vms.backend.driver.DriverStatus;
import com.vms.backend.maintenance.CreateMaintenanceRequest;
import com.vms.backend.maintenance.MaintenanceRecord;
import com.vms.backend.maintenance.MaintenanceRecordRepository;
import com.vms.backend.maintenance.MaintenanceStatus;
import com.vms.backend.maintenance.MaintenanceType;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;

@SpringBootTest(
    properties = {
        "spring.datasource.url=jdbc:h2:mem:dashboard-summary-test;MODE=PostgreSQL;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=create-drop",
        "JWT_SECRET=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
    }
)
@Transactional
class DashboardSummaryIntegrationTest {
    @Autowired
    private VehicleRepository vehicles;

    @Autowired
    private DriverRepository drivers;

    @Autowired
    private DriverAssignmentRepository assignments;

    @Autowired
    private VehicleDocumentRepository documents;

    @Autowired
    private MaintenanceRecordRepository maintenanceRecords;

    @Autowired
    private DashboardSummaryService service;

    @Test
    void aggregatesEachModuleForTheAuthenticatedOwner() {
        UUID ownerId = UUID.randomUUID();
        Jwt jwt = jwt(ownerId);
        Vehicle activeAssigned = saveVehicle(ownerId, "ACTIVE", false);
        saveVehicle(ownerId, "ACTIVE", false);
        saveVehicle(ownerId, "MAINTENANCE", false);
        saveVehicle(ownerId, "INACTIVE", false);
        saveVehicle(ownerId, "ACTIVE", true);
        Vehicle foreignVehicle = saveVehicle(UUID.randomUUID(), "ACTIVE", false);

        Driver assignedDriver = saveDriver(
            ownerId, DriverStatus.ACTIVE, LocalDate.now().plusDays(60));
        Driver availableDriver = saveDriver(
            ownerId, DriverStatus.ACTIVE, LocalDate.now().plusDays(60));
        saveDriver(ownerId, DriverStatus.ON_LEAVE, LocalDate.now().plusDays(60));
        saveDriver(ownerId, DriverStatus.INACTIVE, LocalDate.now().plusDays(60));
        saveDriver(ownerId, DriverStatus.ACTIVE, LocalDate.now().minusDays(1));
        saveDriver(UUID.randomUUID(), DriverStatus.ACTIVE, LocalDate.now().plusDays(60));
        assignments.saveAndFlush(
            new DriverAssignment(activeAssigned, assignedDriver, ownerId, ""));

        saveDocument(activeAssigned, "valid", LocalDate.now().plusDays(60));
        saveDocument(activeAssigned, "expiring", LocalDate.now().plusDays(10));
        saveDocument(activeAssigned, "expired", LocalDate.now().minusDays(1));
        saveDocument(activeAssigned, "no-expiry", null);
        VehicleDocument archived = createDocument(
            activeAssigned, "archived", LocalDate.now().plusDays(60));
        archived.archive();
        documents.saveAndFlush(archived);
        saveDocument(foreignVehicle, "foreign", LocalDate.now().plusDays(60));

        saveMaintenance(activeAssigned, MaintenanceStatus.IN_PROGRESS, null, null);
        saveMaintenance(activeAssigned, MaintenanceStatus.SCHEDULED, null, null);
        saveMaintenance(
            activeAssigned,
            MaintenanceStatus.COMPLETED,
            LocalDate.now(),
            new BigDecimal("1250.50"));
        saveMaintenance(
            activeAssigned,
            MaintenanceStatus.COMPLETED,
            LocalDate.now().minusMonths(1),
            new BigDecimal("700.00"));
        saveMaintenance(
            foreignVehicle,
            MaintenanceStatus.COMPLETED,
            LocalDate.now(),
            new BigDecimal("9999.00"));

        DashboardSummaryResponse summary = service.summary(jwt);

        assertEquals(
            new DashboardSummaryResponse.Vehicles(4, 2, 1, 1, 1, 3),
            summary.vehicles());
        assertEquals(
            new DashboardSummaryResponse.Drivers(5, 1, 1, 1),
            summary.drivers());
        assertEquals(
            new DashboardSummaryResponse.Documents(4, 1, 1, 1, 1),
            summary.documents());
        assertEquals(
            new DashboardSummaryResponse.Maintenance(
                1, 1, 1, new BigDecimal("1250.50"), "BDT"),
            summary.maintenance());

        DashboardSummaryResponse emptySummary = service.summary(jwt(UUID.randomUUID()));
        assertEquals(
            new DashboardSummaryResponse.Vehicles(0, 0, 0, 0, 0, 0),
            emptySummary.vehicles());
        assertEquals(
            new DashboardSummaryResponse.Drivers(0, 0, 0, 0),
            emptySummary.drivers());
        assertEquals(
            new DashboardSummaryResponse.Documents(0, 0, 0, 0, 0),
            emptySummary.documents());
        assertEquals(0, emptySummary.maintenance().inProgress());
        assertEquals(0, emptySummary.maintenance().completedThisMonth());
        assertEquals(0, emptySummary.maintenance().scheduled());
        assertEquals(
            0,
            emptySummary.maintenance().monthlyCost().compareTo(BigDecimal.ZERO));
        assertEquals("BDT", emptySummary.maintenance().currency());
    }

    private Vehicle saveVehicle(UUID ownerId, String status, boolean deleted) {
        Vehicle vehicle = new Vehicle(ownerId);
        String plate = "DASH-%s-%s".formatted(
            status.substring(0, 3),
            UUID.randomUUID().toString().substring(0, 8));
        vehicle.apply(
            new VehicleRequest(
                "Dashboard vehicle",
                "Toyota",
                "Hiace",
                "White",
                12,
                plate,
                2800,
                VehicleType.VAN,
                FuelType.DIESEL,
                VehicleStatus.valueOf(status),
                "Central depot",
                2024,
                "COMMERCIAL",
                ""),
            plate);
        if (deleted) vehicle.softDelete();
        return vehicles.saveAndFlush(vehicle);
    }

    private Driver saveDriver(
            UUID ownerId,
            DriverStatus status,
            LocalDate licenseExpiry) {
        return drivers.saveAndFlush(new Driver(
            ownerId,
            new DriverRequest(
                "Dashboard driver",
                "+880" + UUID.randomUUID().toString().substring(0, 10),
                null,
                "DASH-" + UUID.randomUUID(),
                "Professional",
                licenseExpiry,
                LocalDate.now().minusYears(1),
                "Central depot",
                status,
                "")));
    }

    private void saveDocument(
            Vehicle vehicle,
            String key,
            LocalDate expiryDate) {
        documents.saveAndFlush(createDocument(vehicle, key, expiryDate));
    }

    private VehicleDocument createDocument(
            Vehicle vehicle,
            String key,
            LocalDate expiryDate) {
        return new VehicleDocument(
            vehicle,
            DocumentType.REGISTRATION,
            null,
            "Registration " + key,
            key + ".pdf",
            "dashboard/" + key + "-" + UUID.randomUUID(),
            "application/pdf",
            1024,
            LocalDate.now().minusDays(30),
            expiryDate);
    }

    private void saveMaintenance(
            Vehicle vehicle,
            MaintenanceStatus status,
            LocalDate completedDate,
            BigDecimal cost) {
        maintenanceRecords.saveAndFlush(new MaintenanceRecord(
            vehicle,
            new CreateMaintenanceRequest(
                MaintenanceType.ROUTINE_SERVICE,
                completedDate == null ? LocalDate.now() : completedDate.minusDays(1),
                completedDate,
                cost,
                "Central workshop",
                null,
                status,
                null,
                ""),
            status));
    }

    private static Jwt jwt(UUID ownerId) {
        return Jwt.withTokenValue("test-token")
            .header("alg", "none")
            .subject(ownerId.toString())
            .build();
    }
}
