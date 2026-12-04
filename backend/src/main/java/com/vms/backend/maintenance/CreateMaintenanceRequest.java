package com.vms.backend.maintenance;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.PositiveOrZero;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.LocalDate;

public record CreateMaintenanceRequest(
    @NotNull MaintenanceType maintenanceType,
    @NotNull LocalDate serviceDate,
    LocalDate completedDate,
    @DecimalMin("0.00") @Digits(integer = 10, fraction = 2) BigDecimal cost,
    @NotBlank @Size(max = 150) String workshop,
    @PositiveOrZero Long odometerKm,
    MaintenanceStatus maintenanceStatus,
    LocalDate nextServiceDate,
    @NotNull @Size(max = 5000) String notes
) {}
