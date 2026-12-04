package com.vms.backend.driver;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "drivers")
public class Driver {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(name = "owner_id", nullable = false)
    private UUID ownerId;

    @Column(name = "full_name", nullable = false, length = 100)
    private String fullName;

    @Column(name = "phone_number", nullable = false, length = 20)
    private String phoneNumber;

    @Column(length = 254)
    private String email;

    @Column(name = "license_number", nullable = false, length = 100)
    private String licenseNumber;

    @Column(name = "license_type", nullable = false, length = 50)
    private String licenseType;

    @Column(name = "license_expiry_date", nullable = false)
    private LocalDate licenseExpiryDate;

    @Column(name = "joining_date", nullable = false)
    private LocalDate joiningDate;

    @Column(name = "assigned_depot", nullable = false, length = 100)
    private String assignedDepot;

    @Enumerated(EnumType.STRING)
    @Column(name = "driver_status", nullable = false, length = 30)
    private DriverStatus driverStatus;

    @Column(nullable = false, columnDefinition = "text")
    private String notes;

    @Column(name = "is_deleted", nullable = false)
    private boolean deleted;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected Driver() {}

    public Driver(UUID ownerId, DriverRequest request) {
        this.ownerId = ownerId;
        update(request);
    }

    public void update(DriverRequest request) {
        fullName = request.fullName().trim();
        phoneNumber = request.phoneNumber().trim();
        email = request.email() == null || request.email().isBlank()
            ? null
            : request.email().trim();
        licenseNumber = request.licenseNumber().trim();
        licenseType = request.licenseType().trim();
        licenseExpiryDate = request.licenseExpiryDate();
        joiningDate = request.joiningDate();
        assignedDepot = request.assignedDepot().trim();
        driverStatus = request.driverStatus();
        notes = request.notes() == null ? "" : request.notes().trim();
    }

    public void changeStatus(DriverStatus status) {
        driverStatus = status;
    }

    public void softDelete() {
        deleted = true;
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
    public UUID getOwnerId() { return ownerId; }
    public String getFullName() { return fullName; }
    public String getPhoneNumber() { return phoneNumber; }
    public String getEmail() { return email; }
    public String getLicenseNumber() { return licenseNumber; }
    public String getLicenseType() { return licenseType; }
    public LocalDate getLicenseExpiryDate() { return licenseExpiryDate; }
    public LocalDate getJoiningDate() { return joiningDate; }
    public String getAssignedDepot() { return assignedDepot; }
    public DriverStatus getDriverStatus() { return driverStatus; }
    public String getNotes() { return notes; }
    public boolean isDeleted() { return deleted; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
}
