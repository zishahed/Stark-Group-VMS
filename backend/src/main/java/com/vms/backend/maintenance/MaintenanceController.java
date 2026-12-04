package com.vms.backend.maintenance;

import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
public class MaintenanceController {
    private final MaintenanceService service;

    public MaintenanceController(MaintenanceService service) {
        this.service = service;
    }

    @PostMapping("/vehicles/{id}/maintenance")
    public ResponseEntity<MaintenanceRecordResponse> create(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody CreateMaintenanceRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
            .body(service.create(jwt, id, request));
    }

    @GetMapping("/vehicles/{id}/maintenance")
    public List<MaintenanceRecordResponse> listByVehicle(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id) {
        return service.listByVehicle(jwt, id);
    }

    @GetMapping("/maintenance")
    public List<MaintenanceRecordResponse> listFleet(
            @AuthenticationPrincipal Jwt jwt) {
        return service.listFleet(jwt);
    }

    @GetMapping("/maintenance/{id}")
    public MaintenanceRecordResponse get(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id) {
        return service.get(jwt, id);
    }

    @PutMapping("/maintenance/{id}")
    public MaintenanceRecordResponse update(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody UpdateMaintenanceRequest request) {
        return service.update(jwt, id, request);
    }

    @PatchMapping("/maintenance/{id}/status")
    public MaintenanceRecordResponse changeStatus(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ChangeMaintenanceStatusRequest request) {
        return service.changeStatus(jwt, id, request);
    }
}
