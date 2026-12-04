package com.vms.backend.maintenance;

import com.vms.backend.vehicle.Vehicle;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "maintenance_records")
public class MaintenanceRecord {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "vehicle_id", nullable = false)
    private Vehicle vehicle;

    @Enumerated(EnumType.STRING)
    @Column(name = "maintenance_type", nullable = false, length = 40)
    private MaintenanceType maintenanceType;

    @Column(name = "service_date", nullable = false)
    private LocalDate serviceDate;

    @Column(name = "completed_date")
    private LocalDate completedDate;

    @Column(precision = 12, scale = 2)
    private BigDecimal cost;

    @Column(nullable = false, length = 150)
    private String workshop;

    @Column(name = "odometer_km")
    private Long odometerKm;

    @Enumerated(EnumType.STRING)
    @Column(name = "maintenance_status", nullable = false, length = 30)
    private MaintenanceStatus maintenanceStatus;

    @Column(name = "next_service_date")
    private LocalDate nextServiceDate;

    @Column(nullable = false, columnDefinition = "text")
    private String notes;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected MaintenanceRecord() {}

    public MaintenanceRecord(
            Vehicle vehicle,
            CreateMaintenanceRequest request,
            MaintenanceStatus status) {
        this.vehicle = vehicle;
        this.maintenanceType = request.maintenanceType();
        this.serviceDate = request.serviceDate();
        this.completedDate = request.completedDate();
        this.cost = request.cost();
        this.workshop = request.workshop().trim();
        this.odometerKm = request.odometerKm();
        this.maintenanceStatus = status;
        this.nextServiceDate = request.nextServiceDate();
        this.notes = request.notes().trim();
    }

    public void update(UpdateMaintenanceRequest request) {
        maintenanceType = request.maintenanceType();
        serviceDate = request.serviceDate();
        if (request.completedDate() != null || maintenanceStatus != MaintenanceStatus.COMPLETED) {
            completedDate = request.completedDate();
        }
        cost = request.cost();
        workshop = request.workshop().trim();
        odometerKm = request.odometerKm();
        nextServiceDate = request.nextServiceDate();
        notes = request.notes().trim();
    }

    public void start() {
        maintenanceStatus = MaintenanceStatus.IN_PROGRESS;
    }

    public void complete(LocalDate date, BigDecimal finalCost) {
        maintenanceStatus = MaintenanceStatus.COMPLETED;
        completedDate = date;
        cost = finalCost;
    }

    public void cancel() {
        maintenanceStatus = MaintenanceStatus.CANCELLED;
    }

    @PrePersist
    void beforeInsert() {
        createdAt = Instant.now();
        updatedAt = createdAt;
    }

    @PreUpdate
    void beforeUpdate() {
        updatedAt = Instant.now();
    }

    public UUID getId() { return id; }
    public Vehicle getVehicle() { return vehicle; }
    public MaintenanceType getMaintenanceType() { return maintenanceType; }
    public LocalDate getServiceDate() { return serviceDate; }
    public LocalDate getCompletedDate() { return completedDate; }
    public BigDecimal getCost() { return cost; }
    public String getWorkshop() { return workshop; }
    public Long getOdometerKm() { return odometerKm; }
    public MaintenanceStatus getMaintenanceStatus() { return maintenanceStatus; }
    public LocalDate getNextServiceDate() { return nextServiceDate; }
    public String getNotes() { return notes; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
}
