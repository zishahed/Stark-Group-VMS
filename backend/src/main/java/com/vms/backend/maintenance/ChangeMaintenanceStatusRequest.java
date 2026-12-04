package com.vms.backend.maintenance;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.LocalDate;

public record ChangeMaintenanceStatusRequest(
    @NotNull MaintenanceStatus maintenanceStatus,
    LocalDate completedDate,
    @DecimalMin("0.00") @Digits(integer = 10, fraction = 2) BigDecimal cost
) {}
