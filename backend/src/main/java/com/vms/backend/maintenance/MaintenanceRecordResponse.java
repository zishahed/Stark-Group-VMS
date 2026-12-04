package com.vms.backend.maintenance;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

public record MaintenanceRecordResponse(
    UUID id,
    UUID vehicleId,
    String vehicleName,
    String numberPlate,
    MaintenanceType maintenanceType,
    LocalDate serviceDate,
    LocalDate completedDate,
    BigDecimal cost,
    String workshop,
    Long odometerKm,
    MaintenanceStatus maintenanceStatus,
    LocalDate nextServiceDate,
    String notes,
    Instant createdAt,
    Instant updatedAt
) {
    public static MaintenanceRecordResponse from(MaintenanceRecord record) {
        var vehicle = record.getVehicle();
        return new MaintenanceRecordResponse(
            record.getId(),
            vehicle.getId(),
            vehicle.getVehicleName(),
            vehicle.getNumberPlate(),
            record.getMaintenanceType(),
            record.getServiceDate(),
            record.getCompletedDate(),
            record.getCost(),
            record.getWorkshop(),
            record.getOdometerKm(),
            record.getMaintenanceStatus(),
            record.getNextServiceDate(),
            record.getNotes(),
            record.getCreatedAt(),
            record.getUpdatedAt()
        );
    }
}
