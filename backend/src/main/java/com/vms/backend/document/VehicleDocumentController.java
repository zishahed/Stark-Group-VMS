package com.vms.backend.document;

import jakarta.validation.Valid;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/v1")
public class VehicleDocumentController {
    private final VehicleDocumentService service;

    public VehicleDocumentController(VehicleDocumentService service) {
        this.service = service;
    }

    @PostMapping(
        value = "/vehicles/{id}/documents",
        consumes = MediaType.MULTIPART_FORM_DATA_VALUE
    )
    public ResponseEntity<VehicleDocumentResponse> upload(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestParam DocumentType documentType,
            @RequestParam(required = false) String documentNumber,
            @RequestParam(required = false) String documentName,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate issueDate,
            @RequestParam(required = false)
                @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate expiryDate,
            @RequestPart("file") MultipartFile file) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.upload(
            jwt,
            id,
            documentType,
            documentNumber,
            documentName,
            issueDate,
            expiryDate,
            file
        ));
    }

    @GetMapping("/vehicles/{id}/documents")
    public List<VehicleDocumentResponse> list(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id) {
        return service.list(jwt, id);
    }

    @GetMapping("/documents/{id}")
    public VehicleDocumentResponse get(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id) {
        return service.get(jwt, id);
    }

    @GetMapping("/documents/{id}/download")
    public ResponseEntity<byte[]> download(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id) {
        VehicleDocumentService.DownloadedDocument document =
            service.download(jwt, id);
        return ResponseEntity.ok()
            .contentType(MediaType.parseMediaType(document.contentType()))
            .contentLength(document.content().length)
            .header(HttpHeaders.CACHE_CONTROL, "no-store")
            .header(
                HttpHeaders.CONTENT_DISPOSITION,
                ContentDisposition.attachment()
                    .filename(document.filename(), StandardCharsets.UTF_8)
                    .build()
                    .toString()
            )
            .body(document.content());
    }

    @PutMapping("/documents/{id}")
    public VehicleDocumentResponse update(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody UpdateVehicleDocumentRequest request) {
        return service.update(jwt, id, request);
    }

    @DeleteMapping("/documents/{id}")
    public ResponseEntity<Void> delete(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id) {
        service.delete(jwt, id);
        return ResponseEntity.noContent().build();
    }
}
