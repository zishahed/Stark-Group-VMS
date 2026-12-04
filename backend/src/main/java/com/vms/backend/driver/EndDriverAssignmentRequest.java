package com.vms.backend.driver;

import jakarta.validation.constraints.Size;

public record EndDriverAssignmentRequest(
    @Size(max = 255) String endReason,
    @Size(max = 10000) String notes
) {}
