package com.vms.backend.document;

import java.util.Locale;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.multipart.MultipartFile;

@Component
public class DocumentFileValidator {
    private final long maxFileSizeBytes;

    public DocumentFileValidator(
            @org.springframework.beans.factory.annotation.Value(
                "${vms.documents.max-file-size-bytes:15728640}") long maxFileSizeBytes) {
        this.maxFileSizeBytes = maxFileSizeBytes;
    }

    public ValidatedDocumentFile validate(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw badRequest("Choose a document file to upload");
        }
        if (file.getSize() > maxFileSizeBytes) {
            throw badRequest("Document exceeds the 15 MB file size limit");
        }

        String originalFilename = safeFilename(file.getOriginalFilename());
        byte[] content;
        try {
            content = file.getBytes();
        } catch (java.io.IOException exception) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Unable to read the uploaded document",
                exception
            );
        }

        String contentType = detectContentType(content);
        String extension = extensionOf(originalFilename);
        if (!extensionMatches(extension, contentType)) {
            throw badRequest("The file extension does not match the document contents");
        }

        return new ValidatedDocumentFile(
            originalFilename,
            contentType,
            extension,
            content
        );
    }

    private static String detectContentType(byte[] bytes) {
        if (startsWith(bytes, 0x25, 0x50, 0x44, 0x46, 0x2D)) return "application/pdf";
        if (startsWith(bytes, 0xFF, 0xD8, 0xFF)) return "image/jpeg";
        if (startsWith(bytes, 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A)) {
            return "image/png";
        }
        if (startsWithAscii(bytes, "GIF87a") || startsWithAscii(bytes, "GIF89a")) {
            return "image/gif";
        }
        if (bytes.length >= 12
                && startsWithAscii(bytes, "RIFF")
                && asciiAt(bytes, 8, "WEBP")) {
            return "image/webp";
        }
        throw badRequest("Only PDF, JPEG, PNG, GIF, or WebP documents are allowed");
    }

    private static boolean extensionMatches(String extension, String contentType) {
        return switch (contentType) {
            case "application/pdf" -> extension.equals("pdf");
            case "image/jpeg" -> extension.equals("jpg") || extension.equals("jpeg");
            case "image/png" -> extension.equals("png");
            case "image/gif" -> extension.equals("gif");
            case "image/webp" -> extension.equals("webp");
            default -> false;
        };
    }

    private static String safeFilename(String filename) {
        if (filename == null || filename.isBlank()) {
            throw badRequest("The uploaded file must have a filename");
        }
        String safe = filename.replace('\\', '/');
        safe = safe.substring(safe.lastIndexOf('/') + 1).trim();
        if (safe.isEmpty() || safe.length() > 255 || safe.chars().anyMatch(Character::isISOControl)) {
            throw badRequest("The uploaded filename is invalid");
        }
        return safe;
    }

    private static String extensionOf(String filename) {
        int dot = filename.lastIndexOf('.');
        if (dot < 0 || dot == filename.length() - 1) {
            throw badRequest("The uploaded file must have a supported extension");
        }
        return filename.substring(dot + 1).toLowerCase(Locale.ROOT);
    }

    private static boolean startsWith(byte[] bytes, int... prefix) {
        if (bytes.length < prefix.length) return false;
        for (int i = 0; i < prefix.length; i++) {
            if ((bytes[i] & 0xFF) != prefix[i]) return false;
        }
        return true;
    }

    private static boolean startsWithAscii(byte[] bytes, String prefix) {
        return asciiAt(bytes, 0, prefix);
    }

    private static boolean asciiAt(byte[] bytes, int offset, String value) {
        if (bytes.length < offset + value.length()) return false;
        for (int i = 0; i < value.length(); i++) {
            if (bytes[offset + i] != value.charAt(i)) return false;
        }
        return true;
    }

    private static ResponseStatusException badRequest(String reason) {
        return new ResponseStatusException(HttpStatus.BAD_REQUEST, reason);
    }

    public record ValidatedDocumentFile(
        String originalFilename,
        String contentType,
        String extension,
        byte[] content
    ) {
        public long sizeBytes() {
            return content.length;
        }
    }
}
