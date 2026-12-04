package com.vms.backend.driver;

import com.vms.backend.vehicle.Vehicle;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "driver_assignments")
public class DriverAssignment {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "vehicle_id", nullable = false)
    private Vehicle vehicle;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "driver_id", nullable = false)
    private Driver driver;

    @Column(name = "assigned_at", nullable = false)
    private Instant assignedAt;

    @Column(name = "ended_at")
    private Instant endedAt;

    @Column(name = "assigned_by", nullable = false)
    private UUID assignedBy;

    @Column(nullable = false, columnDefinition = "text")
    private String notes;

    @Column(name = "end_reason", length = 255)
    private String endReason;

    protected DriverAssignment() {}

    public DriverAssignment(
            Vehicle vehicle,
            Driver driver,
            UUID assignedBy,
            String notes) {
        this.vehicle = vehicle;
        this.driver = driver;
        this.assignedBy = assignedBy;
        this.notes = notes == null ? "" : notes.trim();
    }

    public void end(String reason, String notes) {
        endedAt = Instant.now();
        endReason = reason == null || reason.isBlank() ? null : reason.trim();
        if (notes != null && !notes.isBlank()) {
            this.notes = notes.trim();
        }
    }

    @PrePersist
    void beforeInsert() {
        if (assignedAt == null) {
            assignedAt = Instant.now();
        }
    }

    public UUID getId() { return id; }
    public Vehicle getVehicle() { return vehicle; }
    public Driver getDriver() { return driver; }
    public Instant getAssignedAt() { return assignedAt; }
    public Instant getEndedAt() { return endedAt; }
    public UUID getAssignedBy() { return assignedBy; }
    public String getNotes() { return notes; }
    public String getEndReason() { return endReason; }
}
