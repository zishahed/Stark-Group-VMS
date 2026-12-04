package com.vms.backend.notification;

import java.util.List;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/notifications")
public class VehicleDocumentAlertController {
    private final VehicleDocumentAlertService service;

    public VehicleDocumentAlertController(VehicleDocumentAlertService service) {
        this.service = service;
    }

    @GetMapping
    public List<VehicleDocumentAlertResponse> list(
            @AuthenticationPrincipal Jwt jwt) {
        return service.list(jwt);
    }
}
