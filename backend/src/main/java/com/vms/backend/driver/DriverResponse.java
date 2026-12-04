package com.vms.backend.driver;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

public record DriverResponse(
    UUID id,
    String fullName,
    String phoneNumber,
    String email,
    String licenseNumber,
    String licenseType,
    LocalDate licenseExpiryDate,
    LocalDate joiningDate,
    String assignedDepot,
    DriverStatus driverStatus,
    String notes,
    boolean available,
    UUID currentAssignmentId,
    UUID currentVehicleId,
    String currentVehicleName,
    String currentVehicleNumberPlate,
    Instant createdAt,
    Instant updatedAt
) {
    public static DriverResponse from(
            Driver driver,
            DriverAssignment currentAssignment,
            LocalDate today) {
        boolean available = driver.getDriverStatus() == DriverStatus.ACTIVE
            && !driver.getLicenseExpiryDate().isBefore(today)
            && currentAssignment == null;
        return new DriverResponse(
            driver.getId(),
            driver.getFullName(),
            driver.getPhoneNumber(),
            driver.getEmail(),
            driver.getLicenseNumber(),
            driver.getLicenseType(),
            driver.getLicenseExpiryDate(),
            driver.getJoiningDate(),
            driver.getAssignedDepot(),
            driver.getDriverStatus(),
            driver.getNotes(),
            available,
            currentAssignment == null ? null : currentAssignment.getId(),
            currentAssignment == null ? null : currentAssignment.getVehicle().getId(),
            currentAssignment == null
                ? null
                : currentAssignment.getVehicle().getVehicleName(),
            currentAssignment == null
                ? null
                : currentAssignment.getVehicle().getNumberPlate(),
            driver.getCreatedAt(),
            driver.getUpdatedAt()
        );
    }
}
