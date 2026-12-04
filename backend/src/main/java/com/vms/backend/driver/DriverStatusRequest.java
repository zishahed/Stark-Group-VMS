package com.vms.backend.driver;

import jakarta.validation.constraints.NotNull;

public record DriverStatusRequest(@NotNull DriverStatus status) {}
