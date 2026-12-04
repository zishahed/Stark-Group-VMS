package com.vms.backend.driver;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;

public record DriverRequest(
    @NotBlank @Size(max = 100) String fullName,
    @NotBlank @Size(max = 20) String phoneNumber,
    @Email @Size(max = 254) String email,
    @NotBlank @Size(max = 100) String licenseNumber,
    @NotBlank @Size(max = 50) String licenseType,
    @NotNull LocalDate licenseExpiryDate,
    @NotNull LocalDate joiningDate,
    @NotBlank @Size(max = 100) String assignedDepot,
    @NotNull DriverStatus driverStatus,
    @Size(max = 10000) String notes
) {}
