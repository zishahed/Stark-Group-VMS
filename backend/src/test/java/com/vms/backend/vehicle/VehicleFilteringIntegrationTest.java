package com.vms.backend.vehicle;

import static org.junit.jupiter.api.Assertions.assertEquals;

import com.vms.backend.driver.Driver;
import com.vms.backend.driver.DriverAssignment;
import com.vms.backend.driver.DriverAssignmentRepository;
import com.vms.backend.driver.DriverRepository;
import com.vms.backend.driver.DriverRequest;
import com.vms.backend.driver.DriverStatus;
import java.util.UUID;
import java.time.LocalDate;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;

@SpringBootTest(
    properties = {
        "spring.datasource.url=jdbc:h2:mem:vehicle-filter-test;MODE=PostgreSQL;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=create-drop",
        "JWT_SECRET=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
    }
)
@Transactional
class VehicleFilteringIntegrationTest {
    @Autowired
    private VehicleRepository vehicles;

    @Autowired
    private DriverRepository drivers;

    @Autowired
    private DriverAssignmentRepository assignments;

    @Autowired
    private VehicleService service;

    @Test
    void combinesSearchFiltersAndOwnerAndDeletionGuards() {
        UUID ownerId = UUID.randomUUID();
        UUID otherOwnerId = UUID.randomUUID();
        Vehicle matching = saveVehicle(
            ownerId,
            "City vehicle",
            "Toyota",
            "FILTER-001",
            VehicleType.SUV,
            FuelType.DIESEL,
            VehicleStatus.ACTIVE,
            false);
        saveVehicle(
            ownerId,
            "Other status",
            "Toyota",
            "FILTER-002",
            VehicleType.SUV,
            FuelType.DIESEL,
            VehicleStatus.INACTIVE,
            false);
        saveVehicle(
            otherOwnerId,
            "Other owner",
            "Toyota",
            "FILTER-003",
            VehicleType.SUV,
            FuelType.DIESEL,
            VehicleStatus.ACTIVE,
            false);
        saveVehicle(
            ownerId,
            "Deleted",
            "Toyota",
            "FILTER-004",
            VehicleType.SUV,
            FuelType.DIESEL,
            VehicleStatus.ACTIVE,
            true);

        PageResponse<VehicleResponse> result = service.list(
            jwt(ownerId),
            0,
            10,
            "toyota",
            VehicleStatus.ACTIVE,
            VehicleType.SUV,
            FuelType.DIESEL,
            null,
            "numberPlate",
            "asc");

        assertEquals(1, result.total());
        assertEquals(matching.getId(), result.items().getFirst().id());
    }

    @Test
    void filtersVehiclesByInactiveStatus() {
        UUID ownerId = UUID.randomUUID();
        saveVehicle(
            ownerId,
            "Active vehicle",
            "Toyota",
            "FILTER-011",
            VehicleType.SUV,
            FuelType.DIESEL,
            VehicleStatus.ACTIVE,
            false);
        Vehicle inactive = saveVehicle(
            ownerId,
            "Inactive vehicle",
            "Toyota",
            "FILTER-012",
            VehicleType.SUV,
            FuelType.DIESEL,
            VehicleStatus.INACTIVE,
            false);

        PageResponse<VehicleResponse> result = service.list(
            jwt(ownerId),
            0,
            10,
            "",
            VehicleStatus.INACTIVE,
            null,
            null,
            null,
            "createdAt",
            "desc");

        assertEquals(1, result.total());
        assertEquals(inactive.getId(), result.items().getFirst().id());
    }

    @Test
    void filtersVehiclesByCurrentDriverAssignment() {
        UUID ownerId = UUID.randomUUID();
        Vehicle assigned = saveVehicle(
            ownerId,
            "Assigned van",
            "Toyota",
            "FILTER-021",
            VehicleType.VAN,
            FuelType.DIESEL,
            VehicleStatus.ACTIVE,
            false);
        saveVehicle(
            ownerId,
            "Unassigned van",
            "Toyota",
            "FILTER-022",
            VehicleType.VAN,
            FuelType.DIESEL,
            VehicleStatus.ACTIVE,
            false);
        Driver driver = drivers.saveAndFlush(new Driver(
            ownerId,
            new DriverRequest(
                "Assigned driver",
                "+8801700000000",
                null,
                "FILTER-LICENSE-021",
                "Professional",
                LocalDate.now().plusDays(30),
                LocalDate.now().minusYears(1),
                "Central depot",
                DriverStatus.ACTIVE,
                "")));
        assignments.saveAndFlush(
            new DriverAssignment(assigned, driver, ownerId, ""));

        PageResponse<VehicleResponse> assignedResult = service.list(
            jwt(ownerId),
            0,
            10,
            "",
            null,
            null,
            null,
            "ASSIGNED",
            "numberPlate",
            "asc");
        PageResponse<VehicleResponse> unassignedResult = service.list(
            jwt(ownerId),
            0,
            10,
            "",
            null,
            null,
            null,
            "UNASSIGNED",
            "numberPlate",
            "asc");

        assertEquals(1, assignedResult.total());
        assertEquals(assigned.getId(), assignedResult.items().getFirst().id());
        assertEquals(1, unassignedResult.total());
        assertEquals(
            "FILTER-022",
            unassignedResult.items().getFirst().numberPlate());
    }

    @Test
    void enforcesOwnerAndSoftDeletionWithoutOptionalFilters() {
        UUID ownerId = UUID.randomUUID();
        saveVehicle(
            ownerId,
            "Visible",
            "Honda",
            "FILTER-101",
            VehicleType.SEDAN,
            FuelType.PETROL,
            VehicleStatus.ACTIVE,
            false);
        saveVehicle(
            ownerId,
            "Deleted",
            "Honda",
            "FILTER-102",
            VehicleType.SEDAN,
            FuelType.PETROL,
            VehicleStatus.ACTIVE,
            true);
        saveVehicle(
            UUID.randomUUID(),
            "Other owner",
            "Honda",
            "FILTER-103",
            VehicleType.SEDAN,
            FuelType.PETROL,
            VehicleStatus.ACTIVE,
            false);

        PageResponse<VehicleResponse> result = service.list(
            jwt(ownerId),
            0,
            10,
            "",
            null,
            null,
            null,
            null,
            "createdAt",
            "desc");

        assertEquals(1, result.total());
        assertEquals("FILTER-101", result.items().getFirst().numberPlate());
    }

    private Vehicle saveVehicle(
            UUID ownerId,
            String name,
            String manufacturer,
            String plate,
            VehicleType type,
            FuelType fuel,
            VehicleStatus status,
            boolean deleted) {
        Vehicle vehicle = new Vehicle(ownerId);
        vehicle.apply(
            new VehicleRequest(
                name,
                manufacturer,
                "Test model",
                "White",
                5,
                plate,
                1500,
                type,
                fuel,
                status,
                "Central depot",
                2024,
                "PRIVATE",
                ""),
            plate);
        if (deleted) {
            vehicle.softDelete();
        }
        return vehicles.saveAndFlush(vehicle);
    }

    private static Jwt jwt(UUID ownerId) {
        return Jwt.withTokenValue("test-token")
            .header("alg", "none")
            .subject(ownerId.toString())
            .build();
    }
}
