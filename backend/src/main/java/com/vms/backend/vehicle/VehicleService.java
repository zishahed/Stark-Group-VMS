package com.vms.backend.vehicle;

import com.vms.backend.maintenance.MaintenanceRecordRepository;
import com.vms.backend.maintenance.MaintenanceStatus;
import java.time.Year;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.data.domain.Sort.Direction;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;


@Service
public class VehicleService {
    private static final Set<String> SORT_FIELDS = Set.of(
        "vehicleName",
        "numberPlate",
        "manufacturer",
        "manufactureYear",
        "createdAt",
        "updatedAt"
    );

    private final VehicleRepository vehicles;
    private final MaintenanceRecordRepository maintenanceRecords;

    public VehicleService(
            VehicleRepository vehicles,
            MaintenanceRecordRepository maintenanceRecords) {
        this.vehicles = vehicles;
        this.maintenanceRecords = maintenanceRecords;
    }

    @Transactional(readOnly = true)
    public PageResponse<VehicleResponse> list(
            Jwt jwt,
            int page,
            int size,
            String search,
            VehicleStatus status,
            VehicleType vehicleType,
            FuelType fuelType,
            String assignmentStatus,
            String sortBy,
            String direction) {
        if (page < 0 || size < 1) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid pagination parameters");
        }
        String q = search == null ? "" : search.trim();
        if (q.length() > 100) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Search is too long");
        }
        String normalizedAssignmentStatus = assignmentStatus == null
            ? ""
            : assignmentStatus.trim().toUpperCase(Locale.ROOT);
        if (!normalizedAssignmentStatus.isEmpty()
                && !normalizedAssignmentStatus.equals("ASSIGNED")
                && !normalizedAssignmentStatus.equals("UNASSIGNED")) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Assignment status must be ASSIGNED or UNASSIGNED");
        }
        String sortField = sortBy == null ? "createdAt" : sortBy.trim();
        if (!SORT_FIELDS.contains(sortField)) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Unsupported sort field"
            );
        }
        String normalizedDirection = direction == null
            ? "desc"
            : direction.trim().toLowerCase(Locale.ROOT);
        Direction sortDirection = switch (normalizedDirection) {
            case "asc" -> Direction.ASC;
            case "desc" -> Direction.DESC;
            default -> throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Sort direction must be asc or desc"
            );
        };

        Specification<Vehicle> specification = VehicleSpecification
            .ownedBy(owner(jwt))
            .and(VehicleSpecification.notDeleted());
        if (status != null) {
            specification = specification.and(
                VehicleSpecification.hasStatus(status));
        }
        if (vehicleType != null) {
            specification = specification.and(
                VehicleSpecification.hasVehicleType(vehicleType));
        }
        if (fuelType != null) {
            specification = specification.and(
                VehicleSpecification.hasFuelType(fuelType));
        }
        if (!normalizedAssignmentStatus.isEmpty()) {
            specification = specification.and(
                VehicleSpecification.hasAssignmentStatus(
                    normalizedAssignmentStatus.equals("ASSIGNED")));
        }
        if (!q.isEmpty()) {
            specification = specification.and(
                VehicleSpecification.matchesSearch(q));
        }

        Sort sort = Sort.by(
            new Sort.Order(sortDirection, sortField),
            new Sort.Order(sortDirection, "id")
        );
        var pageable = PageRequest.of(page, Math.min(size, 50), sort);
        return PageResponse.from(
            vehicles.findAll(specification, pageable).map(VehicleResponse::from)
        );
    }

    @Transactional(readOnly = true)
    public FleetSummaryResponse summary(Jwt jwt) {
        UUID ownerId = owner(jwt);
        long total = vehicles.countByOwnerIdAndDeletedFalse(ownerId);
        long active = vehicles.countByOwnerIdAndDeletedFalseAndStatus(ownerId, VehicleStatus.ACTIVE);
        long assigned = vehicles.countCurrentAssignmentsByOwner(ownerId);
        long assignedActive = vehicles.countCurrentAssignmentsByOwnerAndStatus(
            ownerId,
            VehicleStatus.ACTIVE);
        long maintenance = vehicles.countByOwnerIdAndDeletedFalseAndStatus(ownerId, VehicleStatus.MAINTENANCE);
        long inactive = vehicles.countByOwnerIdAndDeletedFalseAndStatus(ownerId, VehicleStatus.INACTIVE);
        return new FleetSummaryResponse(
            total,
            active,
            Math.max(0, active - assignedActive),
            assigned,
            maintenance,
            inactive);
    }

    @Transactional(readOnly = true)
    public VehicleResponse get(Jwt jwt, UUID id) {
        return VehicleResponse.from(owned(jwt, id));
    }

    @Transactional
    public VehicleResponse add(Jwt jwt, VehicleRequest data) {
        checkYear(data.manufactureYear());
        if (data.status() == VehicleStatus.MAINTENANCE) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Set vehicle maintenance status through a maintenance record"
            );
        }
        // Automatically classify and format the number plate.
        String plate = generatePlate(data);
        // Prevent duplicate active number plates.
        if (vehicles.existsByNumberPlateAndDeletedFalse(plate)) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "Vehicle number plate already exists"
            );
        }
        var vehicle = new Vehicle(owner(jwt));
        vehicle.apply(data, plate);
        return VehicleResponse.from(
            vehicles.saveAndFlush(vehicle)
        );
    }

    @Transactional
    public VehicleResponse update(
            Jwt jwt,
            UUID id,
            VehicleRequest data) {
        var vehicle = ownedForUpdate(jwt, id);
        checkYear(data.manufactureYear());
        boolean maintenanceInProgress =
            maintenanceRecords.existsByVehicleIdAndMaintenanceStatus(
                id, MaintenanceStatus.IN_PROGRESS);
        if (maintenanceInProgress && data.status() != VehicleStatus.MAINTENANCE) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "Vehicle status cannot change while maintenance is in progress"
            );
        }
        if (!maintenanceInProgress
                && data.status() == VehicleStatus.MAINTENANCE) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Set vehicle maintenance status through a maintenance record"
            );
        }
        // Automatically classify and format the number plate.
        String plate = generatePlate(data);
        // Exclude the current vehicle when checking duplicates.
        if (vehicles.existsByNumberPlateAndDeletedFalseAndIdNot(
                plate, id)) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "Vehicle number plate already exists"
            );
        }
        vehicle.apply(data, plate);
        return VehicleResponse.from(
            vehicles.saveAndFlush(vehicle)
        );
    }

    @Transactional
    public VehicleResponse changeStatus(
            Jwt jwt,
            UUID id,
            VehicleStatusRequest request) {
        var vehicle = ownedForUpdate(jwt, id);
        if (maintenanceRecords.existsByVehicleIdAndMaintenanceStatus(
                id, MaintenanceStatus.IN_PROGRESS)) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "Vehicle status cannot change while maintenance is in progress"
            );
        }
        if (request.status() == VehicleStatus.MAINTENANCE) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Set vehicle maintenance status through a maintenance record"
            );
        }
        vehicle.changeOperationalStatus(request.status());
        return VehicleResponse.from(vehicles.saveAndFlush(vehicle));
    }

    @Transactional
    public void delete(Jwt jwt, UUID id) {
        var vehicle = ownedForUpdate(jwt, id);
        if (maintenanceRecords.existsByVehicleIdAndMaintenanceStatus(
                id, MaintenanceStatus.IN_PROGRESS)) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "Cancel or complete in-progress maintenance before deleting the vehicle"
            );
        }
        vehicle.softDelete();
        vehicles.saveAndFlush(vehicle);
    }
    private Vehicle owned(Jwt jwt, UUID id) {
        return vehicles.findByIdAndOwnerIdAndDeletedFalse(id, owner(jwt))
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Vehicle not found"));
    }
    private Vehicle ownedForUpdate(Jwt jwt, UUID id) {
        return vehicles.findOwnedForUpdate(id, owner(jwt))
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Vehicle not found"));
    }
    private static void checkYear(int year) {
        if (year > Year.now().getValue()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                "Manufacture year cannot be in the future");
        }
    }

    private static String generatePlate(VehicleRequest data) {
    try {
        String plateClass = VehiclePlateClassifier.classify(
            data.vehicleType().name(),
            data.engineCc(),
            data.registrationUsage()
        );
        return NumberPlateFormatter.format(
            plateClass,
            data.numberPlate()
        );
    } catch (IllegalArgumentException ex) {
        throw new ResponseStatusException(
            HttpStatus.BAD_REQUEST,
            ex.getMessage()
            );
        }
    }   
    private UUID owner(Jwt jwt) { return UUID.fromString(jwt.getSubject()); }
}
