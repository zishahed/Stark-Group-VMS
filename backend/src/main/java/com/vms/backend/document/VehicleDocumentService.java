package com.vms.backend.document;

import com.vms.backend.vehicle.Vehicle;
import com.vms.backend.vehicle.VehicleRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;

@Service
public class VehicleDocumentService {
    private final VehicleDocumentRepository documents;
    private final VehicleRepository vehicles;
    private final DocumentFileValidator fileValidator;
    private final CloudinaryDocumentStorage storage;

    public VehicleDocumentService(
            VehicleDocumentRepository documents,
            VehicleRepository vehicles,
            DocumentFileValidator fileValidator,
            CloudinaryDocumentStorage storage) {
        this.documents = documents;
        this.vehicles = vehicles;
        this.fileValidator = fileValidator;
        this.storage = storage;
    }

    @Transactional(readOnly = true)
    public List<VehicleDocumentResponse> list(Jwt jwt, UUID vehicleId) {
        UUID ownerId = owner(jwt);
        vehicles.findByIdAndOwnerIdAndDeletedFalse(vehicleId, ownerId)
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.NOT_FOUND,
                "Vehicle not found"
            ));
        return documents.findVisibleByVehicleAndOwner(vehicleId, ownerId)
            .stream()
            .map(VehicleDocumentResponse::from)
            .toList();
    }

    @Transactional(readOnly = true)
    public VehicleDocumentResponse get(Jwt jwt, UUID documentId) {
        return VehicleDocumentResponse.from(owned(jwt, documentId));
    }

    @Transactional
    public VehicleDocumentResponse upload(
            Jwt jwt,
            UUID vehicleId,
            DocumentType documentType,
            String documentNumber,
            String documentName,
            LocalDate issueDate,
            LocalDate expiryDate,
            MultipartFile file) {
        UUID ownerId = owner(jwt);
        Vehicle vehicle = vehicles.findByIdAndOwnerIdAndDeletedFalse(vehicleId, ownerId)
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.NOT_FOUND,
                "Vehicle not found"
            ));
        validateDates(issueDate, expiryDate);
        String normalizedName = documentName(documentType, documentName);
        String normalizedNumber = optionalTrim(documentNumber);
        if (normalizedNumber != null && normalizedNumber.length() > 100) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Document number must be at most 100 characters"
            );
        }
        DocumentFileValidator.ValidatedDocumentFile validatedFile =
            fileValidator.validate(file);

        String generatedKey = "vehicle-documents/%s/%s.%s".formatted(
            vehicleId,
            UUID.randomUUID(),
            validatedFile.extension()
        );
        String storageKey = storage.upload(validatedFile.content(), generatedKey);
        List<VehicleDocument> currentVersions =
            documents.findByVehicleIdAndDocumentTypeAndDocumentNameAndCurrentTrueAndDeletedFalse(
                vehicleId,
                documentType,
                normalizedName
            );
        currentVersions.forEach(VehicleDocument::archive);
        documents.flush();

        VehicleDocument document = new VehicleDocument(
            vehicle,
            documentType,
            normalizedNumber,
            normalizedName,
            validatedFile.originalFilename(),
            storageKey,
            validatedFile.contentType(),
            validatedFile.sizeBytes(),
            issueDate,
            expiryDate
        );
        return VehicleDocumentResponse.from(documents.saveAndFlush(document));
    }

    @Transactional
    public VehicleDocumentResponse update(
            Jwt jwt,
            UUID documentId,
            UpdateVehicleDocumentRequest request) {
        VehicleDocument document = owned(jwt, documentId);
        validateDates(request.issueDate(), request.expiryDate());
        document.update(
            request.documentType(),
            optionalTrim(request.documentNumber()),
            request.documentName().trim(),
            request.issueDate(),
            request.expiryDate()
        );
        return VehicleDocumentResponse.from(documents.saveAndFlush(document));
    }

    @Transactional
    public void delete(Jwt jwt, UUID documentId) {
        VehicleDocument document = owned(jwt, documentId);
        document.softDelete();
        documents.saveAndFlush(document);
    }

    @Transactional(readOnly = true)
    public DownloadedDocument download(Jwt jwt, UUID documentId) {
        VehicleDocument document = owned(jwt, documentId);
        return new DownloadedDocument(
            storage.download(document.getStorageKey()),
            document.getContentType(),
            document.getOriginalFilename()
        );
    }

    private VehicleDocument owned(Jwt jwt, UUID documentId) {
        return documents.findVisibleByIdAndOwner(documentId, owner(jwt))
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.NOT_FOUND,
                "Document not found"
            ));
    }

    private static void validateDates(LocalDate issueDate, LocalDate expiryDate) {
        if (issueDate == null) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Issue date is required"
            );
        }
        if (expiryDate != null && expiryDate.isBefore(issueDate)) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Expiry date cannot be before issue date"
            );
        }
    }

    private static String documentName(DocumentType type, String name) {
        String normalized = optionalTrim(name);
        if (normalized == null) {
            return switch (type) {
                case REGISTRATION -> "Registration certificate";
                case TAX_TOKEN -> "Tax token";
                case INSURANCE -> "Insurance certificate";
                case FITNESS_CERTIFICATE -> "Fitness certificate";
                case ROUTE_PERMIT -> "Route permit";
                case OTHER -> "Vehicle document";
            };
        }
        if (normalized.length() > 150) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Document name must be at most 150 characters"
            );
        }
        return normalized;
    }

    private static String optionalTrim(String value) {
        if (value == null || value.isBlank()) return null;
        return value.trim();
    }

    private UUID owner(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }

    public record DownloadedDocument(byte[] content, String contentType, String filename) {}
}
