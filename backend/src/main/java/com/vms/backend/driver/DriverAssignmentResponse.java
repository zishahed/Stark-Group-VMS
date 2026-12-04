package com.vms.backend.driver;

import java.time.Instant;
import java.util.UUID;

public record DriverAssignmentResponse(
    UUID id,
    UUID vehicleId,
    String vehicleName,
    String vehicleNumberPlate,
    UUID driverId,
    String driverName,
    String licenseNumber,
    Instant assignedAt,
    Instant endedAt,
    UUID assignedBy,
    String notes,
    String endReason
) {
    public static DriverAssignmentResponse from(DriverAssignment assignment) {
        return new DriverAssignmentResponse(
            assignment.getId(),
            assignment.getVehicle().getId(),
            assignment.getVehicle().getVehicleName(),
            assignment.getVehicle().getNumberPlate(),
            assignment.getDriver().getId(),
            assignment.getDriver().getFullName(),
            assignment.getDriver().getLicenseNumber(),
            assignment.getAssignedAt(),
            assignment.getEndedAt(),
            assignment.getAssignedBy(),
            assignment.getNotes(),
            assignment.getEndReason()
        );
    }
}
