CREATE TABLE drivers (
    id UUID PRIMARY KEY,
    owner_id UUID NOT NULL REFERENCES app_users(id),
    full_name VARCHAR(100) NOT NULL,
    phone_number VARCHAR(20) NOT NULL,
    email VARCHAR(254),
    license_number VARCHAR(100) NOT NULL,
    license_type VARCHAR(50) NOT NULL,
    license_expiry_date DATE NOT NULL,
    joining_date DATE NOT NULL,
    assigned_depot VARCHAR(100) NOT NULL,
    driver_status VARCHAR(30) NOT NULL CHECK (
        driver_status IN ('ACTIVE', 'ON_LEAVE', 'INACTIVE')
    ),
    notes TEXT NOT NULL DEFAULT '',
    is_deleted BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX ux_drivers_owner_license_active
    ON drivers (owner_id, lower(license_number))
    WHERE is_deleted = false;
CREATE INDEX ix_drivers_owner_active_name
    ON drivers (owner_id, full_name)
    WHERE is_deleted = false;
CREATE INDEX ix_drivers_license_expiry_active
    ON drivers (owner_id, license_expiry_date)
    WHERE is_deleted = false;

CREATE TABLE driver_assignments (
    id UUID PRIMARY KEY,
    vehicle_id UUID NOT NULL REFERENCES vehicles(id),
    driver_id UUID NOT NULL REFERENCES drivers(id),
    assigned_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ended_at TIMESTAMPTZ,
    assigned_by UUID NOT NULL REFERENCES app_users(id),
    notes TEXT NOT NULL DEFAULT '',
    end_reason VARCHAR(255),
    CONSTRAINT ck_driver_assignment_end_time
        CHECK (ended_at IS NULL OR ended_at >= assigned_at)
);

CREATE UNIQUE INDEX ux_current_vehicle_assignment
    ON driver_assignments (vehicle_id)
    WHERE ended_at IS NULL;
CREATE UNIQUE INDEX ux_current_driver_assignment
    ON driver_assignments (driver_id)
    WHERE ended_at IS NULL;
CREATE INDEX ix_driver_assignments_vehicle_history
    ON driver_assignments (vehicle_id, assigned_at DESC);
CREATE INDEX ix_driver_assignments_driver_history
    ON driver_assignments (driver_id, assigned_at DESC);

CREATE UNIQUE INDEX ux_drivers_owner_phone_active
    ON drivers (owner_id, btrim(phone_number))
    WHERE is_deleted = false;

CREATE UNIQUE INDEX ux_drivers_owner_email_active
    ON drivers (owner_id, lower(btrim(email)))
    WHERE is_deleted = false
        AND email IS NOT NULL
        AND btrim(email) <> '';
