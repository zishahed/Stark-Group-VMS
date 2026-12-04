package com.vms.backend.maintenance;

import com.vms.backend.vehicle.Vehicle;
import com.vms.backend.vehicle.VehicleRepository;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class MaintenanceService {
    private final MaintenanceRecordRepository records;
    private final VehicleRepository vehicles;

    public MaintenanceService(
            MaintenanceRecordRepository records,
            VehicleRepository vehicles) {
        this.records = records;
        this.vehicles = vehicles;
    }

    @Transactional
    public MaintenanceRecordResponse create(
            Jwt jwt,
            UUID vehicleId,
            CreateMaintenanceRequest request) {
        UUID ownerId = owner(jwt);
        Vehicle vehicle = ownedVehicleForUpdate(vehicleId, ownerId);
        validateDates(
            request.serviceDate(),
            request.completedDate(),
            request.nextServiceDate());
        MaintenanceStatus status = request.maintenanceStatus() == null
            ? MaintenanceStatus.SCHEDULED
            : request.maintenanceStatus();
        if (status != MaintenanceStatus.SCHEDULED
                && status != MaintenanceStatus.IN_PROGRESS) {
            throw badRequest(
                "New maintenance records must be scheduled or in progress");
        }
        if (request.completedDate() != null) {
            throw badRequest(
                "Use the status endpoint to complete maintenance");
        }

        if (status == MaintenanceStatus.IN_PROGRESS) {
            vehicle.beginMaintenance();
            vehicles.saveAndFlush(vehicle);
        }
        MaintenanceRecord record = new MaintenanceRecord(
            vehicle, request, status);
        return MaintenanceRecordResponse.from(records.saveAndFlush(record));
    }

    @Transactional(readOnly = true)
    public List<MaintenanceRecordResponse> listByVehicle(
            Jwt jwt,
            UUID vehicleId) {
        UUID ownerId = owner(jwt);
        vehicles.findByIdAndOwnerIdAndDeletedFalse(vehicleId, ownerId)
            .orElseThrow(() -> notFound("Vehicle not found"));
        return records.findVisibleByVehicleAndOwner(vehicleId, ownerId)
            .stream()
            .map(MaintenanceRecordResponse::from)
            .toList();
    }

    @Transactional(readOnly = true)
    public List<MaintenanceRecordResponse> listFleet(Jwt jwt) {
        return records.findVisibleByOwner(owner(jwt))
            .stream()
            .map(MaintenanceRecordResponse::from)
            .toList();
    }

    @Transactional(readOnly = true)
    public MaintenanceRecordResponse get(Jwt jwt, UUID recordId) {
        return MaintenanceRecordResponse.from(owned(jwt, recordId));
    }

    @Transactional
    public MaintenanceRecordResponse update(
            Jwt jwt,
            UUID recordId,
            UpdateMaintenanceRequest request) {
        MaintenanceRecord record = owned(jwt, recordId);
        validateDates(
            request.serviceDate(),
            request.completedDate(),
            request.nextServiceDate());
        if (record.getMaintenanceStatus() != MaintenanceStatus.COMPLETED
                && request.completedDate() != null) {
            throw badRequest(
                "A completion date can only be set on completed maintenance");
        }
        if (record.getMaintenanceStatus() == MaintenanceStatus.COMPLETED
                && request.completedDate() == null) {
            throw badRequest(
                "Completed maintenance must keep its completion date");
        }
        record.update(request);
        return MaintenanceRecordResponse.from(records.saveAndFlush(record));
    }

    @Transactional
    public MaintenanceRecordResponse changeStatus(
            Jwt jwt,
            UUID recordId,
            ChangeMaintenanceStatusRequest request) {
        UUID ownerId = owner(jwt);
        MaintenanceRecord record = records
            .findVisibleByIdAndOwnerForUpdate(recordId, ownerId)
            .orElseThrow(() -> notFound("Maintenance record not found"));
        Vehicle vehicle = ownedVehicleForUpdate(
            record.getVehicle().getId(), ownerId);
        MaintenanceStatus current = record.getMaintenanceStatus();
        MaintenanceStatus next = request.maintenanceStatus();

        if (current == next) {
            return MaintenanceRecordResponse.from(record);
        }
        if (current == MaintenanceStatus.SCHEDULED
                && next == MaintenanceStatus.IN_PROGRESS) {
            vehicle.beginMaintenance();
            vehicles.saveAndFlush(vehicle);
            record.start();
        } else if (current == MaintenanceStatus.IN_PROGRESS
                && next == MaintenanceStatus.COMPLETED) {
            LocalDate completedDate = request.completedDate();
            if (completedDate == null) {
                throw badRequest(
                    "A completion date is required to complete maintenance");
            }
            validateDates(record.getServiceDate(), completedDate, null);
            BigDecimal finalCost = request.cost() == null
                ? record.getCost()
                : request.cost();
            record.complete(completedDate, finalCost);
        } else if ((current == MaintenanceStatus.SCHEDULED
                    || current == MaintenanceStatus.IN_PROGRESS)
                && next == MaintenanceStatus.CANCELLED) {
            record.cancel();
        } else {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "Invalid maintenance status transition");
        }

        records.saveAndFlush(record);
        if (current == MaintenanceStatus.IN_PROGRESS
                && !records.existsByVehicleIdAndMaintenanceStatus(
                    vehicle.getId(), MaintenanceStatus.IN_PROGRESS)) {
            vehicle.restoreStatusAfterMaintenance();
            vehicles.saveAndFlush(vehicle);
        }
        return MaintenanceRecordResponse.from(record);
    }

    private MaintenanceRecord owned(Jwt jwt, UUID recordId) {
        return records.findVisibleByIdAndOwner(recordId, owner(jwt))
            .orElseThrow(() -> notFound("Maintenance record not found"));
    }

    private Vehicle ownedVehicleForUpdate(UUID vehicleId, UUID ownerId) {
        return vehicles.findOwnedForUpdate(vehicleId, ownerId)
            .orElseThrow(() -> notFound("Vehicle not found"));
    }

    private static void validateDates(
            LocalDate serviceDate,
            LocalDate completedDate,
            LocalDate nextServiceDate) {
        if (serviceDate == null) {
            throw badRequest("Service date is required");
        }
        if (completedDate != null && completedDate.isBefore(serviceDate)) {
            throw badRequest("Completion date cannot precede service date");
        }
        if (nextServiceDate != null && nextServiceDate.isBefore(serviceDate)) {
            throw badRequest("Next service date cannot precede service date");
        }
    }

    private UUID owner(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }

    private static ResponseStatusException notFound(String message) {
        return new ResponseStatusException(HttpStatus.NOT_FOUND, message);
    }

    private static ResponseStatusException badRequest(String message) {
        return new ResponseStatusException(HttpStatus.BAD_REQUEST, message);
    }
}
