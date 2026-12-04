package com.vms.backend.driver;

import com.vms.backend.vehicle.Vehicle;
import com.vms.backend.vehicle.VehicleRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class DriverService {
    private final DriverRepository drivers;
    private final VehicleRepository vehicles;
    private final DriverAssignmentRepository assignments;

    public DriverService(
            DriverRepository drivers,
            VehicleRepository vehicles,
            DriverAssignmentRepository assignments) {
        this.drivers = drivers;
        this.vehicles = vehicles;
        this.assignments = assignments;
    }

    @Transactional(readOnly = true)
    public List<DriverResponse> list(Jwt jwt) {
        UUID ownerId = owner(jwt);
        Map<UUID, DriverAssignment> currentByDriver = assignments
            .findCurrentByOwner(ownerId)
            .stream()
            .collect(Collectors.toMap(
                assignment -> assignment.getDriver().getId(),
                Function.identity()));
        LocalDate today = LocalDate.now();
        return drivers.findAllByOwnerIdAndDeletedFalseOrderByFullNameAsc(ownerId)
            .stream()
            .map(driver -> DriverResponse.from(
                driver,
                currentByDriver.get(driver.getId()),
                today))
            .toList();
    }

    @Transactional(readOnly = true)
    public DriverResponse get(Jwt jwt, UUID driverId) {
        UUID ownerId = owner(jwt);
        Driver driver = owned(driverId, ownerId);
        return DriverResponse.from(
            driver,
            assignments.findCurrentByDriverAndOwner(driverId, ownerId)
                .orElse(null),
            LocalDate.now());
    }

    @Transactional
    public DriverResponse create(Jwt jwt, DriverRequest request) {
        UUID ownerId = owner(jwt);
        ensureLicenseAvailable(ownerId, request.licenseNumber(), null);
        Driver driver = new Driver(ownerId, request);
        drivers.saveAndFlush(driver);
        return DriverResponse.from(driver, null, LocalDate.now());
    }

    @Transactional
    public DriverResponse update(
            Jwt jwt,
            UUID driverId,
            DriverRequest request) {
        UUID ownerId = owner(jwt);
        Driver driver = ownedForUpdate(driverId, ownerId);
        ensureLicenseAvailable(ownerId, request.licenseNumber(), driverId);
        driver.update(request);
        drivers.saveAndFlush(driver);
        return DriverResponse.from(
            driver,
            assignments.findCurrentByDriverAndOwner(driverId, ownerId)
                .orElse(null),
            LocalDate.now());
    }

    @Transactional
    public DriverResponse changeStatus(
            Jwt jwt,
            UUID driverId,
            DriverStatusRequest request) {
        UUID ownerId = owner(jwt);
        Driver driver = ownedForUpdate(driverId, ownerId);
        driver.changeStatus(request.status());
        drivers.saveAndFlush(driver);
        return DriverResponse.from(
            driver,
            assignments.findCurrentByDriverAndOwner(driverId, ownerId)
                .orElse(null),
            LocalDate.now());
    }

    @Transactional
    public void delete(Jwt jwt, UUID driverId) {
        UUID ownerId = owner(jwt);
        Driver driver = ownedForUpdate(driverId, ownerId);
        if (assignments.existsByDriverIdAndEndedAtIsNull(driverId)) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "End the driver's current vehicle assignment before deleting");
        }
        driver.softDelete();
        drivers.saveAndFlush(driver);
    }

    @Transactional
    public DriverAssignmentResponse assign(
            Jwt jwt,
            UUID vehicleId,
            CreateDriverAssignmentRequest request) {
        UUID ownerId = owner(jwt);
        Vehicle vehicle = vehicles.findOwnedForUpdate(vehicleId, ownerId)
            .orElseThrow(() -> notFound("Vehicle not found"));
        Driver driver = ownedForUpdate(request.driverId(), ownerId);

        if (driver.getDriverStatus() != DriverStatus.ACTIVE) {
            throw conflict("Only active drivers can be assigned");
        }
        if (driver.getLicenseExpiryDate().isBefore(LocalDate.now())) {
            throw conflict("The driver's licence has expired");
        }

        DriverAssignment currentForVehicle = assignments
            .findCurrentByVehicleAndOwner(vehicleId, ownerId)
            .orElse(null);
        if (currentForVehicle != null
                && currentForVehicle.getDriver().getId().equals(driver.getId())) {
            return DriverAssignmentResponse.from(currentForVehicle);
        }

        if (assignments.findCurrentByDriverAndOwner(driver.getId(), ownerId)
                .isPresent()) {
            throw conflict("The driver is already assigned to another vehicle");
        }

        if (currentForVehicle != null) {
            currentForVehicle.end("Reassigned to another driver", null);
            assignments.saveAndFlush(currentForVehicle);
        }

        DriverAssignment assignment = new DriverAssignment(
            vehicle,
            driver,
            ownerId,
            request.notes());
        return DriverAssignmentResponse.from(
            assignments.saveAndFlush(assignment));
    }

    @Transactional(readOnly = true)
    public List<DriverAssignmentResponse> listByVehicle(
            Jwt jwt,
            UUID vehicleId) {
        UUID ownerId = owner(jwt);
        vehicles.findByIdAndOwnerIdAndDeletedFalse(vehicleId, ownerId)
            .orElseThrow(() -> notFound("Vehicle not found"));
        return assignments.findByVehicleAndOwner(vehicleId, ownerId)
            .stream()
            .map(DriverAssignmentResponse::from)
            .toList();
    }

    @Transactional(readOnly = true)
    public DriverAssignmentResponse currentByVehicle(
            Jwt jwt,
            UUID vehicleId) {
        UUID ownerId = owner(jwt);
        vehicles.findByIdAndOwnerIdAndDeletedFalse(vehicleId, ownerId)
            .orElseThrow(() -> notFound("Vehicle not found"));
        return assignments.findCurrentByVehicleAndOwner(vehicleId, ownerId)
            .map(DriverAssignmentResponse::from)
            .orElse(null);
    }

    @Transactional(readOnly = true)
    public List<DriverAssignmentResponse> listByDriver(
            Jwt jwt,
            UUID driverId) {
        UUID ownerId = owner(jwt);
        owned(driverId, ownerId);
        return assignments.findByDriverAndOwner(driverId, ownerId)
            .stream()
            .map(DriverAssignmentResponse::from)
            .toList();
    }

    @Transactional
    public DriverAssignmentResponse endAssignment(
            Jwt jwt,
            UUID assignmentId,
            EndDriverAssignmentRequest request) {
        UUID ownerId = owner(jwt);
        DriverAssignment assignment = assignments
            .findByIdAndOwnerForUpdate(assignmentId, ownerId)
            .orElseThrow(() -> notFound("Driver assignment not found"));
        if (assignment.getEndedAt() != null) {
            throw conflict("This driver assignment has already ended");
        }
        assignment.end(request.endReason(), request.notes());
        return DriverAssignmentResponse.from(
            assignments.saveAndFlush(assignment));
    }

    private Driver owned(UUID driverId, UUID ownerId) {
        return drivers.findByIdAndOwnerIdAndDeletedFalse(driverId, ownerId)
            .orElseThrow(() -> notFound("Driver not found"));
    }

    private Driver ownedForUpdate(UUID driverId, UUID ownerId) {
        return drivers.findOwnedForUpdate(driverId, ownerId)
            .orElseThrow(() -> notFound("Driver not found"));
    }

    private void ensureLicenseAvailable(
            UUID ownerId,
            String licenseNumber,
            UUID exceptDriverId) {
        boolean exists = exceptDriverId == null
            ? drivers.existsByOwnerIdAndLicenseNumberIgnoreCaseAndDeletedFalse(
                ownerId, licenseNumber.trim())
            : drivers
                .existsByOwnerIdAndLicenseNumberIgnoreCaseAndDeletedFalseAndIdNot(
                    ownerId, licenseNumber.trim(), exceptDriverId);
        if (exists) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "A driver with this licence number already exists");
        }
    }

    private static UUID owner(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }

    private static ResponseStatusException notFound(String message) {
        return new ResponseStatusException(HttpStatus.NOT_FOUND, message);
    }

    private static ResponseStatusException conflict(String message) {
        return new ResponseStatusException(HttpStatus.CONFLICT, message);
    }
}
