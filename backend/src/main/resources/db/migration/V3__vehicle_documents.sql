CREATE TABLE vehicle_documents (
    id UUID PRIMARY KEY,
    vehicle_id UUID NOT NULL REFERENCES vehicles(id),
    document_type VARCHAR(40) NOT NULL CHECK (
        document_type IN (
            'REGISTRATION',
            'TAX_TOKEN',
            'INSURANCE',
            'FITNESS_CERTIFICATE',
            'ROUTE_PERMIT',
            'OTHER'
        )
    ),
    document_number VARCHAR(100),
    document_name VARCHAR(150) NOT NULL,
    original_filename VARCHAR(255) NOT NULL,
    storage_key VARCHAR(500) NOT NULL UNIQUE,
    content_type VARCHAR(100) NOT NULL,
    file_size_bytes BIGINT NOT NULL CHECK (file_size_bytes > 0),
    issue_date DATE NOT NULL,
    expiry_date DATE CHECK (expiry_date IS NULL OR expiry_date >= issue_date),
    is_current BOOLEAN NOT NULL DEFAULT true,
    uploaded_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    is_deleted BOOLEAN NOT NULL DEFAULT false
);

CREATE UNIQUE INDEX ux_vehicle_documents_current_name
    ON vehicle_documents (vehicle_id, document_type, document_name)
    WHERE is_current = true AND is_deleted = false;

CREATE INDEX ix_vehicle_documents_vehicle_active
    ON vehicle_documents (vehicle_id, uploaded_at DESC)
    WHERE is_deleted = false;
