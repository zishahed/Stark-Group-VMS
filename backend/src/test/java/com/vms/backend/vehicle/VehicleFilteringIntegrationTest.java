package com.vms.backend.vehicle;

import static org.junit.jupiter.api.Assertions.assertEquals;

import java.util.UUID;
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
