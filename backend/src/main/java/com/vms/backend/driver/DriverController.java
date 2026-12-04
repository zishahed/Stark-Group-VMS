package com.vms.backend.driver;

import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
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
public class DriverController {
    private final DriverService service;

    public DriverController(DriverService service) {
        this.service = service;
    }

    @GetMapping("/drivers")
    public List<DriverResponse> list(@AuthenticationPrincipal Jwt jwt) {
        return service.list(jwt);
    }

    @GetMapping("/drivers/{id}")
    public DriverResponse get(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id) {
        return service.get(jwt, id);
    }

    @PostMapping("/drivers")
    public ResponseEntity<DriverResponse> create(
            @AuthenticationPrincipal Jwt jwt,
            @Valid @RequestBody DriverRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
            .body(service.create(jwt, request));
    }

    @PutMapping("/drivers/{id}")
    public DriverResponse update(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody DriverRequest request) {
        return service.update(jwt, id, request);
    }

    @DeleteMapping("/drivers/{id}")
    public ResponseEntity<Void> delete(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id) {
        service.delete(jwt, id);
        return ResponseEntity.noContent().build();
    }

    @PatchMapping("/drivers/{id}/status")
    public DriverResponse changeStatus(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody DriverStatusRequest request) {
        return service.changeStatus(jwt, id, request);
    }

    @PostMapping("/vehicles/{id}/assignments")
    public ResponseEntity<DriverAssignmentResponse> assign(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody CreateDriverAssignmentRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
            .body(service.assign(jwt, id, request));
    }

    @GetMapping("/vehicles/{id}/assignments")
    public List<DriverAssignmentResponse> listByVehicle(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id) {
        return service.listByVehicle(jwt, id);
    }

    @GetMapping("/vehicles/{id}/assignments/current")
    public ResponseEntity<DriverAssignmentResponse> currentByVehicle(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id) {
        DriverAssignmentResponse current = service.currentByVehicle(jwt, id);
        return current == null
            ? ResponseEntity.noContent().build()
            : ResponseEntity.ok(current);
    }

    @GetMapping("/drivers/{id}/assignments")
    public List<DriverAssignmentResponse> listByDriver(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id) {
        return service.listByDriver(jwt, id);
    }

    @PatchMapping("/assignments/{id}/end")
    public DriverAssignmentResponse endAssignment(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody EndDriverAssignmentRequest request) {
        return service.endAssignment(jwt, id, request);
    }
}
