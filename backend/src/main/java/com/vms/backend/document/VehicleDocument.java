package com.vms.backend.document;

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
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "vehicle_documents")
public class VehicleDocument {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "vehicle_id", nullable = false)
    private Vehicle vehicle;

    @Enumerated(EnumType.STRING)
    @Column(name = "document_type", nullable = false, length = 40)
    private DocumentType documentType;

    @Column(name = "document_number", length = 100)
    private String documentNumber;

    @Column(name = "document_name", nullable = false, length = 150)
    private String documentName;

    @Column(name = "original_filename", nullable = false, length = 255)
    private String originalFilename;

    @Column(name = "storage_key", nullable = false, unique = true, length = 500)
    private String storageKey;

    @Column(name = "content_type", nullable = false, length = 100)
    private String contentType;

    @Column(name = "file_size_bytes", nullable = false)
    private long fileSizeBytes;

    @Column(name = "issue_date", nullable = false)
    private LocalDate issueDate;

    @Column(name = "expiry_date")
    private LocalDate expiryDate;

    @Column(name = "is_current", nullable = false)
    private boolean current = true;

    @Column(name = "uploaded_at", nullable = false)
    private Instant uploadedAt;

    @Column(name = "is_deleted", nullable = false)
    private boolean deleted;

    protected VehicleDocument() {}

    public VehicleDocument(
            Vehicle vehicle,
            DocumentType documentType,
            String documentNumber,
            String documentName,
            String originalFilename,
            String storageKey,
            String contentType,
            long fileSizeBytes,
            LocalDate issueDate,
            LocalDate expiryDate) {
        this.vehicle = vehicle;
        this.documentType = documentType;
        this.documentNumber = documentNumber;
        this.documentName = documentName;
        this.originalFilename = originalFilename;
        this.storageKey = storageKey;
        this.contentType = contentType;
        this.fileSizeBytes = fileSizeBytes;
        this.issueDate = issueDate;
        this.expiryDate = expiryDate;
    }

    public void archive() {
        current = false;
    }

    public void update(
            DocumentType documentType,
            String documentNumber,
            String documentName,
            LocalDate issueDate,
            LocalDate expiryDate) {
        this.documentType = documentType;
        this.documentNumber = documentNumber;
        this.documentName = documentName;
        this.issueDate = issueDate;
        this.expiryDate = expiryDate;
    }

    public void softDelete() {
        deleted = true;
        current = false;
    }

    @PrePersist
    void beforeInsert() {
        uploadedAt = Instant.now();
    }

    public UUID getId() { return id; }
    public Vehicle getVehicle() { return vehicle; }
    public DocumentType getDocumentType() { return documentType; }
    public String getDocumentNumber() { return documentNumber; }
    public String getDocumentName() { return documentName; }
    public String getOriginalFilename() { return originalFilename; }
    public String getStorageKey() { return storageKey; }
    public String getContentType() { return contentType; }
    public long getFileSizeBytes() { return fileSizeBytes; }
    public LocalDate getIssueDate() { return issueDate; }
    public LocalDate getExpiryDate() { return expiryDate; }
    public boolean isCurrent() { return current; }
    public Instant getUploadedAt() { return uploadedAt; }
}
