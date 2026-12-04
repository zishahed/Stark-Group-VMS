package com.vms.backend.document;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.web.server.ResponseStatusException;

class DocumentFileValidatorTest {
    private final DocumentFileValidator validator =
        new DocumentFileValidator(1024);

    @Test
    void acceptsPdfByItsContentSignature() {
        var file = new MockMultipartFile(
            "file",
            "registration.pdf",
            "text/plain",
            new byte[] {'%', 'P', 'D', 'F', '-', '1'}
        );

        var validated = validator.validate(file);

        assertEquals("application/pdf", validated.contentType());
        assertEquals("pdf", validated.extension());
    }

    @Test
    void acceptsImageByItsContentSignature() {
        var file = new MockMultipartFile(
            "file",
            "vehicle.png",
            "application/octet-stream",
            new byte[] {
                (byte) 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A
            }
        );

        assertEquals("image/png", validator.validate(file).contentType());
    }

    @Test
    void rejectsUnsupportedContentEvenWhenFilenameLooksAllowed() {
        var file = new MockMultipartFile(
            "file",
            "registration.pdf",
            "application/pdf",
            "not a pdf".getBytes()
        );

        assertThrows(ResponseStatusException.class, () -> validator.validate(file));
    }

    @Test
    void rejectsExtensionThatDoesNotMatchTheFileSignature() {
        var file = new MockMultipartFile(
            "file",
            "registration.png",
            "image/png",
            new byte[] {'%', 'P', 'D', 'F', '-', '1'}
        );

        assertThrows(ResponseStatusException.class, () -> validator.validate(file));
    }

    @Test
    void rejectsFilesOverTheConfiguredLimit() {
        var file = new MockMultipartFile(
            "file",
            "registration.pdf",
            "application/pdf",
            new byte[1025]
        );

        assertThrows(ResponseStatusException.class, () -> validator.validate(file));
    }
}
