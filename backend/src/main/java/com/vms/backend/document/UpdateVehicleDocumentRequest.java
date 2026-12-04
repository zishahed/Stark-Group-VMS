package com.vms.backend.document;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;

public record UpdateVehicleDocumentRequest(
    @NotNull DocumentType documentType,
    @Size(max = 100) String documentNumber,
    @NotBlank @Size(max = 150) String documentName,
    @NotNull LocalDate issueDate,
    LocalDate expiryDate
) {}
