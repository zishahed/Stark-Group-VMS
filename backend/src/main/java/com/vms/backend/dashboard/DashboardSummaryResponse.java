package com.vms.backend.dashboard;

import java.math.BigDecimal;

public record DashboardSummaryResponse(
    Vehicles vehicles,
    Drivers drivers,
    Documents documents,
    Maintenance maintenance
) {
    public record Vehicles(
        long total,
        long active,
        long maintenance,
        long inactive,
        long assigned,
        long unassigned
    ) {}

    public record Drivers(
        long total,
        long assigned,
        long available,
        long onLeave
    ) {}

    public record Documents(
        long total,
        long valid,
        long expiringSoon,
        long expired,
        long notApplicable
    ) {}

    public record Maintenance(
        long inProgress,
        long completedThisMonth,
        long scheduled,
        BigDecimal monthlyCost,
        String currency
    ) {}
}
