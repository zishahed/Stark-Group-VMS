package com.vms.backend.vehicle;

import com.vms.backend.driver.DriverAssignment;
import jakarta.persistence.criteria.Root;
import jakarta.persistence.criteria.Subquery;
import java.util.Locale;
import java.util.UUID;
import org.springframework.data.jpa.domain.Specification;

public final class VehicleSpecification {
    private VehicleSpecification() {}

    public static Specification<Vehicle> ownedBy(UUID ownerId) {
        return (root, query, builder) ->
            builder.equal(root.get("ownerId"), ownerId);
    }

    public static Specification<Vehicle> notDeleted() {
        return (root, query, builder) ->
            builder.isFalse(root.get("deleted"));
    }

    public static Specification<Vehicle> hasStatus(VehicleStatus status) {
        return (root, query, builder) ->
            builder.equal(root.get("status"), status);
    }

    public static Specification<Vehicle> hasVehicleType(VehicleType type) {
        return (root, query, builder) ->
            builder.equal(root.get("vehicleType"), type);
    }

    public static Specification<Vehicle> hasFuelType(FuelType type) {
        return (root, query, builder) ->
            builder.equal(root.get("fuelType"), type);
    }

    public static Specification<Vehicle> hasAssignmentStatus(boolean assigned) {
        return (root, query, builder) -> {
            Subquery<UUID> currentAssignments = query.subquery(UUID.class);
            Root<DriverAssignment> assignment =
                currentAssignments.from(DriverAssignment.class);
            currentAssignments
                .select(assignment.get("vehicle").get("id"))
                .where(
                    builder.equal(assignment.get("vehicle"), root),
                    builder.equal(
                        assignment.get("driver").get("ownerId"),
                        root.get("ownerId")),
                    builder.isNull(assignment.get("endedAt")));
            var hasCurrentAssignment = builder.exists(currentAssignments);
            return assigned
                ? hasCurrentAssignment
                : builder.not(hasCurrentAssignment);
        };
    }

    public static Specification<Vehicle> matchesSearch(String value) {
        String pattern = "%" + value.trim().toLowerCase(Locale.ROOT) + "%";
        return (root, query, builder) -> builder.or(
            builder.like(
                builder.lower(root.get("vehicleName")),
                pattern),
            builder.like(
                builder.lower(root.get("numberPlate")),
                pattern),
            builder.like(
                builder.lower(root.get("assignedDepot")),
                pattern),
            builder.like(
                builder.lower(root.get("manufacturer")),
                pattern)
        );
    }
}
