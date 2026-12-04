ALTER TABLE vehicles
    ADD COLUMN pre_maintenance_status VARCHAR(30)
        CHECK (pre_maintenance_status IN ('ACTIVE', 'INACTIVE'));

CREATE TABLE maintenance_records (
    id UUID PRIMARY KEY,
    vehicle_id UUID NOT NULL REFERENCES vehicles(id),
    maintenance_type VARCHAR(40) NOT NULL CHECK (
        maintenance_type IN (
            'ROUTINE_SERVICE',
            'ENGINE_REPAIR',
            'OIL_CHANGE',
            'TYRE_REPLACEMENT',
            'BRAKE_SERVICE',
            'BATTERY_REPLACEMENT',
            'ELECTRICAL_REPAIR',
            'INSPECTION',
            'OTHER'
        )
    ),
    service_date DATE NOT NULL,
    completed_date DATE,
    cost DECIMAL(12, 2) CHECK (cost IS NULL OR cost >= 0),
    workshop VARCHAR(150) NOT NULL,
    odometer_km BIGINT CHECK (odometer_km IS NULL OR odometer_km >= 0),
    maintenance_status VARCHAR(30) NOT NULL CHECK (
        maintenance_status IN ('SCHEDULED', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED')
    ),
    next_service_date DATE,
    notes TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_maintenance_completed_date
        CHECK (completed_date IS NULL OR completed_date >= service_date)
);

CREATE INDEX ix_maintenance_vehicle_service_date
    ON maintenance_records (vehicle_id, service_date DESC, created_at DESC);

CREATE INDEX ix_maintenance_status
    ON maintenance_records (maintenance_status, service_date DESC);
