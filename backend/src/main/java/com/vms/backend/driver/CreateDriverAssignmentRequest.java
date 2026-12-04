package com.vms.backend.driver;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.UUID;

public record CreateDriverAssignmentRequest(
    @NotNull UUID driverId,
    @Size(max = 10000) String notes
) {}
