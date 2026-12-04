package com.vms.backend.dashboard;

import com.vms.backend.document.VehicleDocumentRepository;
import com.vms.backend.driver.DriverRepository;
import com.vms.backend.maintenance.MaintenanceRecordRepository;
import com.vms.backend.vehicle.VehicleRepository;
import java.math.BigDecimal;
import java.util.UUID;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class DashboardSummaryService {
    private final VehicleRepository vehicles;
    private final DriverRepository drivers;
    private final VehicleDocumentRepository documents;
    private final MaintenanceRecordRepository maintenanceRecords;

    public DashboardSummaryService(
            VehicleRepository vehicles,
            DriverRepository drivers,
            VehicleDocumentRepository documents,
            MaintenanceRecordRepository maintenanceRecords) {
        this.vehicles = vehicles;
        this.drivers = drivers;
        this.documents = documents;
        this.maintenanceRecords = maintenanceRecords;
    }

    @Transactional(readOnly = true)
    public DashboardSummaryResponse summary(Jwt jwt) {
        UUID ownerId = UUID.fromString(jwt.getSubject());
        Object[] vehicleCounts = vehicles.dashboardSummary(ownerId).getFirst();
        Object[] driverCounts = drivers.dashboardSummary(ownerId).getFirst();
        Object[] documentCounts = documents.dashboardSummary(ownerId).getFirst();
        Object[] maintenanceCounts = maintenanceRecords.dashboardSummary(ownerId).getFirst();

        return new DashboardSummaryResponse(
            new DashboardSummaryResponse.Vehicles(
                count(vehicleCounts[0]),
                count(vehicleCounts[1]),
                count(vehicleCounts[2]),
                count(vehicleCounts[3]),
                count(vehicleCounts[4]),
                count(vehicleCounts[5])),
            new DashboardSummaryResponse.Drivers(
                count(driverCounts[0]),
                count(driverCounts[1]),
                count(driverCounts[2]),
                count(driverCounts[3])),
            new DashboardSummaryResponse.Documents(
                count(documentCounts[0]),
                count(documentCounts[1]),
                count(documentCounts[2]),
                count(documentCounts[3]),
                count(documentCounts[4])),
            new DashboardSummaryResponse.Maintenance(
                count(maintenanceCounts[0]),
                count(maintenanceCounts[1]),
                count(maintenanceCounts[2]),
                decimal(maintenanceCounts[3]),
                "BDT"));
    }

    private static long count(Object value) {
        return ((Number) value).longValue();
    }

    private static BigDecimal decimal(Object value) {
        return value instanceof BigDecimal amount
            ? amount
            : new BigDecimal(value.toString());
    }
}
