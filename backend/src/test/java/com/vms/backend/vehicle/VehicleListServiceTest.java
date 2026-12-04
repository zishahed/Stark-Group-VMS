package com.vms.backend.vehicle;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.vms.backend.maintenance.MaintenanceRecordRepository;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.server.ResponseStatusException;

@ExtendWith(MockitoExtension.class)
class VehicleListServiceTest {
    private static final UUID OWNER_ID = UUID.randomUUID();

    @Mock
    private VehicleRepository vehicles;

    @Mock
    private MaintenanceRecordRepository maintenanceRecords;

    private VehicleService service;
    private Jwt jwt;

    @BeforeEach
    void setUp() {
        service = new VehicleService(vehicles, maintenanceRecords);
        jwt = Jwt.withTokenValue("test-token")
            .header("alg", "none")
            .subject(OWNER_ID.toString())
            .build();
    }

    @Test
    void appliesAllowlistedSortAndStableVehicleIdTieBreaker() {
        when(vehicles.findAll(
                any(Specification.class),
                any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of()));

        service.list(
            jwt,
            0,
            10,
            "toyota",
            VehicleStatus.ACTIVE,
            VehicleType.SUV,
            FuelType.DIESEL,
            null,
            "numberPlate",
            "asc");

        ArgumentCaptor<Pageable> pageable = ArgumentCaptor.forClass(Pageable.class);
        verify(vehicles).findAll(any(Specification.class), pageable.capture());
        List<Sort.Order> orders = pageable.getValue().getSort().toList();
        assertEquals(List.of("numberPlate", "id"), orders.stream()
            .map(Sort.Order::getProperty)
            .toList());
        assertEquals(Sort.Direction.ASC, orders.getFirst().getDirection());
        assertEquals(Sort.Direction.ASC, orders.getLast().getDirection());
    }

    @Test
    void rejectsUnsupportedSortFieldsAndDirections() {
        ResponseStatusException sortFieldError = assertThrows(
            ResponseStatusException.class,
            () -> service.list(
                jwt,
                0,
                10,
                "",
                null,
                null,
                null,
                null,
                "ownerId",
                "asc"));
        assertEquals(HttpStatus.BAD_REQUEST, sortFieldError.getStatusCode());

        ResponseStatusException directionError = assertThrows(
            ResponseStatusException.class,
            () -> service.list(
                jwt,
                0,
                10,
                "",
                null,
                null,
                null,
                null,
                "createdAt",
                "sideways"));
        assertEquals(HttpStatus.BAD_REQUEST, directionError.getStatusCode());

        verify(vehicles, never()).findAll(
            any(Specification.class),
            any(Pageable.class));
    }

    @Test
    void acceptsSupportedAssignmentStatusFilters() {
        when(vehicles.findAll(
                any(Specification.class),
                any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of()));

        service.list(
            jwt,
            0,
            10,
            "",
            null,
            null,
            null,
            "assigned",
            "createdAt",
            "desc");

        verify(vehicles).findAll(
            any(Specification.class),
            any(Pageable.class));
    }

    @Test
    void rejectsUnsupportedAssignmentStatusFilters() {
        ResponseStatusException exception = assertThrows(
            ResponseStatusException.class,
            () -> service.list(
                jwt,
                0,
                10,
                "",
                null,
                null,
                null,
                "UNAVAILABLE",
                "createdAt",
                "desc"));

        assertEquals(HttpStatus.BAD_REQUEST, exception.getStatusCode());
        verify(vehicles, never()).findAll(
            any(Specification.class),
            any(Pageable.class));
    }
}
