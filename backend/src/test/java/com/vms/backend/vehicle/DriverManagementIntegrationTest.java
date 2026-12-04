package com.vms.backend.vehicle;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.vms.backend.driver.CreateDriverAssignmentRequest;
import com.vms.backend.driver.Driver;
import com.vms.backend.driver.DriverAssignmentRepository;
import com.vms.backend.driver.DriverAssignmentResponse;
import com.vms.backend.driver.DriverRepository;
import com.vms.backend.driver.DriverRequest;
import com.vms.backend.driver.DriverService;
import com.vms.backend.driver.DriverStatus;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@SpringBootTest(
    properties = {
        "spring.datasource.url=jdbc:h2:mem:driver-test;MODE=PostgreSQL;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=create-drop",
        "JWT_SECRET=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
    }
)
@Transactional
class DriverManagementIntegrationTest {
    @Autowired
    private DriverRepository drivers;

    @Autowired
    private VehicleRepository vehicles;

    @Autowired
    private DriverAssignmentRepository assignments;

    @Autowired
    private DriverService service;

    @Autowired
    private VehicleService vehicleService;

    @Test
    void reassigningVehicleKeepsHistoryAndCalculatesAvailability() {
        UUID ownerId = UUID.randomUUID();
        Jwt jwt = jwt(ownerId);
        Vehicle vehicle = saveVehicle(ownerId);
        Driver firstDriver = saveDriver(ownerId, "DRV-LICENSE-1", DriverStatus.ACTIVE);
        Driver secondDriver = saveDriver(ownerId, "DRV-LICENSE-2", DriverStatus.ACTIVE);

        DriverAssignmentResponse first = service.assign(
            jwt,
            vehicle.getId(),
            new CreateDriverAssignmentRequest(firstDriver.getId(), "Morning shift"));
        DriverAssignmentResponse second = service.assign(
            jwt,
            vehicle.getId(),
            new CreateDriverAssignmentRequest(secondDriver.getId(), "Evening shift"));

        assertEquals(firstDriver.getId(), first.driverId());
        assertEquals(secondDriver.getId(), second.driverId());
        assertTrue(first.endedAt() == null);
        assertEquals("Reassigned to another driver",
            assignments.findById(first.id()).orElseThrow().getEndReason());
        assertEquals(2, service.listByVehicle(jwt, vehicle.getId()).size());

        var responses = service.list(jwt);
        assertTrue(responses.stream()
            .filter(driver -> driver.id().equals(firstDriver.getId()))
            .findFirst().orElseThrow().available());
        assertFalse(responses.stream()
            .filter(driver -> driver.id().equals(secondDriver.getId()))
            .findFirst().orElseThrow().available());
        assertEquals(second.id(),
            service.currentByVehicle(jwt, vehicle.getId()).id());
        var summary = vehicleService.summary(jwt);
        assertEquals(1, summary.assigned());
        assertEquals(0, summary.available());
    }

    @Test
    void assignmentRejectsUnavailableDriversAndForeignVehicles() {
        UUID ownerId = UUID.randomUUID();
        Jwt jwt = jwt(ownerId);
        Vehicle vehicle = saveVehicle(ownerId);
        Driver onLeave = saveDriver(ownerId, "DRV-LEAVE", DriverStatus.ON_LEAVE);
        Driver expired = saveDriver(
            ownerId,
            "DRV-EXPIRED",
            DriverStatus.ACTIVE,
            LocalDate.now().minusDays(1));

        assertThrows(
            ResponseStatusException.class,
            () -> service.assign(
                jwt,
                vehicle.getId(),
                new CreateDriverAssignmentRequest(onLeave.getId(), "")));
        assertThrows(
            ResponseStatusException.class,
            () -> service.assign(
                jwt,
                vehicle.getId(),
                new CreateDriverAssignmentRequest(expired.getId(), "")));
        assertThrows(
            ResponseStatusException.class,
            () -> service.assign(
                jwt(UUID.randomUUID()),
                vehicle.getId(),
                new CreateDriverAssignmentRequest(onLeave.getId(), "")));
    }

    private Vehicle saveVehicle(UUID ownerId) {
        Vehicle vehicle = new Vehicle(ownerId);
        vehicle.apply(
            new VehicleRequest(
                "Fleet van",
                "Toyota",
                "Hiace",
                "White",
                12,
                "DRIVER-TEST-PLATE",
                2800,
                VehicleType.VAN,
                FuelType.DIESEL,
                VehicleStatus.ACTIVE,
                "Central depot",
                2024,
                "COMMERCIAL",
                ""),
            "DRIVER-TEST-PLATE");
        return vehicles.saveAndFlush(vehicle);
    }

    private Driver saveDriver(
            UUID ownerId,
            String license,
            DriverStatus status) {
        return saveDriver(
            ownerId,
            license,
            status,
            LocalDate.now().plusDays(30));
    }

    private Driver saveDriver(
            UUID ownerId,
            String license,
            DriverStatus status,
            LocalDate expiry) {
        Driver driver = new Driver(
            ownerId,
            new DriverRequest(
                "Test Driver",
                "+8801700000000",
                null,
                license,
                "Professional",
                expiry,
                LocalDate.now().minusYears(1),
                "Central depot",
                status,
                ""));
        return drivers.saveAndFlush(driver);
    }

    private static Jwt jwt(UUID ownerId) {
        return Jwt.withTokenValue("test-token")
            .header("alg", "none")
            .subject(ownerId.toString())
            .build();
    }
}
