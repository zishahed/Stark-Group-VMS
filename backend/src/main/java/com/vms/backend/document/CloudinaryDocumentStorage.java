package com.vms.backend.document;

import com.cloudinary.Cloudinary;
import com.cloudinary.utils.ObjectUtils;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Instant;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

@Service
public class CloudinaryDocumentStorage {
    private static final Logger LOGGER =
        LoggerFactory.getLogger(CloudinaryDocumentStorage.class);
    private final Cloudinary cloudinary;
    private final boolean configured;
    private final HttpClient httpClient = HttpClient.newBuilder()
        .followRedirects(HttpClient.Redirect.NORMAL)
        .build();

    public CloudinaryDocumentStorage(
            Cloudinary cloudinary,
            @Value("${vms.cloudinary.cloud-name:}") String cloudName,
            @Value("${vms.cloudinary.api-key:}") String apiKey,
            @Value("${vms.cloudinary.api-secret:}") String apiSecret) {
        this.cloudinary = cloudinary;
        this.configured = !cloudName.isBlank() && !apiKey.isBlank() && !apiSecret.isBlank();
    }

    public String upload(byte[] contents, String storageKey) {
        requireConfiguration();
        try {
            Map<?, ?> result = cloudinary.uploader().upload(
                contents,
                ObjectUtils.asMap(
                    "resource_type", "raw",
                    "type", "authenticated",
                    "public_id", storageKey,
                    "overwrite", false,
                    "unique_filename", false,
                    "use_filename", false
                )
            );
            Object publicId = result.get("public_id");
            if (!(publicId instanceof String id) || id.isBlank()) {
                throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Cloud storage did not return a document key"
                );
            }
            return id;
        } catch (IOException exception) {
            LOGGER.error("Cloudinary document upload failed", exception);
            throw new ResponseStatusException(
                HttpStatus.BAD_GATEWAY,
                "Unable to store the uploaded document",
                exception
            );
        }
    }

    public byte[] download(String storageKey) {
        requireConfiguration();
        String downloadUrl = privateDownloadUrl(storageKey);
        HttpRequest request = HttpRequest.newBuilder(URI.create(downloadUrl)).GET().build();
        try {
            HttpResponse<byte[]> response = httpClient.send(
                request,
                HttpResponse.BodyHandlers.ofByteArray()
            );
            if (response.statusCode() != 200) {
                LOGGER.warn(
                    "Cloudinary document download returned HTTP {}",
                    response.statusCode()
                );
                throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Unable to retrieve the stored document"
                );
            }
            return response.body();
        } catch (IOException exception) {
            LOGGER.error("Cloudinary document download failed", exception);
            throw new ResponseStatusException(
                HttpStatus.BAD_GATEWAY,
                "Unable to retrieve the stored document",
                exception
            );
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw new ResponseStatusException(
                HttpStatus.SERVICE_UNAVAILABLE,
                "Document download was interrupted",
                exception
            );
        }
    }

    private String privateDownloadUrl(String storageKey) {
        try {
            int extensionStart = storageKey.lastIndexOf('.');
            if (extensionStart < 0 || extensionStart == storageKey.length() - 1) {
                throw new IllegalStateException("Stored document key has no file extension");
            }
            return cloudinary.privateDownload(
                storageKey,
                storageKey.substring(extensionStart + 1),
                ObjectUtils.asMap(
                    "resource_type", "raw",
                    "type", "authenticated",
                    "expires_at", Instant.now().plusSeconds(60).getEpochSecond(),
                    "attachment", true
                )
            );
        } catch (Exception exception) {
            LOGGER.error("Could not sign Cloudinary document download", exception);
            throw new ResponseStatusException(
                HttpStatus.BAD_GATEWAY,
                "Unable to authorize the stored document download",
                exception
            );
        }
    }

    private void requireConfiguration() {
        if (!configured) {
            throw new ResponseStatusException(
                HttpStatus.SERVICE_UNAVAILABLE,
                "Document storage is not configured"
            );
        }
    }
}
