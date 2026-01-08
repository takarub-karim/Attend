-- See README.md for setup steps.
-- Full schema with constraints + triggers + audit + monthly summaries.

BEGIN;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

DO $$ BEGIN CREATE TYPE user_role AS ENUM ('super_admin','manager','employee'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE schedule_status AS ENUM ('draft','published'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE overtime_status AS ENUM ('pending','approved','rejected'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE TYPE attendance_event_type AS ENUM ('check_in','check_out','break_start','break_end'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE TABLE IF NOT EXISTS users(
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  role user_role NOT NULL,
  username VARCHAR(50) UNIQUE NOT NULL,
  password_hash TEXT NOT NULL,
  full_name VARCHAR(120) NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  must_change_password BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS departments(
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name VARCHAR(120) UNIQUE NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS employees(
  user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  manager_id UUID NULL REFERENCES users(id),
  department_id UUID NULL REFERENCES departments(id),
  job_title VARCHAR(120),
  hire_date DATE,
  country_code VARCHAR(2) NOT NULL DEFAULT 'EG',
  bank_account VARCHAR(120),
  address TEXT,
  marital_status VARCHAR(60),
  photo_filename VARCHAR(120),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS devices(
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  serial_number VARCHAR(120) UNIQUE NOT NULL,
  device_type VARCHAR(120),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS employee_allowed_devices(
  employee_id UUID NOT NULL REFERENCES employees(user_id) ON DELETE CASCADE,
  device_id UUID NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  slot SMALLINT NOT NULL CHECK(slot IN (1,2)),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY(employee_id, slot),
  UNIQUE(employee_id, device_id)
);

CREATE TABLE IF NOT EXISTS system_settings(
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

INSERT INTO system_settings(key,value) VALUES
('grace_period_minutes','15'),
('break_limit_minutes','60'),
('policies_text','')
ON CONFLICT(key) DO NOTHING;

CREATE TABLE IF NOT EXISTS weekly_schedules(
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  employee_id UUID NOT NULL REFERENCES employees(user_id) ON DELETE CASCADE,
  week_start_date DATE NOT NULL,
  status schedule_status NOT NULL DEFAULT 'draft',
  created_by UUID NOT NULL REFERENCES users(id),
  published_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(employee_id, week_start_date)
);

CREATE TABLE IF NOT EXISTS schedule_shifts(
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  schedule_id UUID NOT NULL REFERENCES weekly_schedules(id) ON DELETE CASCADE,
  day_date DATE NOT NULL,
  shift_type VARCHAR(80),
  start_time TIME NOT NULL,
  end_time TIME NOT NULL,
  overtime_hours NUMERIC(4,2) NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(schedule_id, day_date)
);

CREATE TABLE IF NOT EXISTS overtime_requests(
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  employee_id UUID NOT NULL REFERENCES employees(user_id) ON DELETE CASCADE,
  manager_id UUID REFERENCES users(id),
  date DATE NOT NULL,
  hours NUMERIC(4,2) NOT NULL CHECK(hours > 0),
  note TEXT,
  status overtime_status NOT NULL DEFAULT 'pending',
  decision_note TEXT,
  decided_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS attendance_sessions(
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  employee_id UUID NOT NULL REFERENCES employees(user_id) ON DELETE CASCADE,
  schedule_shift_id UUID REFERENCES schedule_shifts(id) ON DELETE SET NULL,
  check_in_at TIMESTAMPTZ,
  check_out_at TIMESTAMPTZ,
  check_in_device_id UUID REFERENCES devices(id) ON DELETE SET NULL,
  check_in_device_serial VARCHAR(120),
  check_in_device_type VARCHAR(120),
  is_foreign_device BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS breaks(
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id UUID NOT NULL REFERENCES attendance_sessions(id) ON DELETE CASCADE,
  start_at TIMESTAMPTZ NOT NULL,
  end_at TIMESTAMPTZ,
  minutes INT NOT NULL DEFAULT 0 CHECK(minutes >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS attendance_events(
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id UUID NOT NULL REFERENCES attendance_sessions(id) ON DELETE CASCADE,
  employee_id UUID NOT NULL REFERENCES employees(user_id) ON DELETE CASCADE,
  event_type attendance_event_type NOT NULL,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  device_serial VARCHAR(120),
  device_type VARCHAR(120),
  meta JSONB NOT NULL DEFAULT '{}'::jsonb
);

CREATE TABLE IF NOT EXISTS notifications(
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  recipient_user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  type VARCHAR(80) NOT NULL,
  title VARCHAR(160) NOT NULL,
  body TEXT NOT NULL,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  meta JSONB NOT NULL DEFAULT '{}'::jsonb
);

CREATE TABLE IF NOT EXISTS foreign_device_log(
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  employee_id UUID NOT NULL REFERENCES employees(user_id) ON DELETE CASCADE,
  manager_id UUID REFERENCES users(id),
  session_id UUID REFERENCES attendance_sessions(id) ON DELETE SET NULL,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  serial_number VARCHAR(120) NOT NULL,
  device_type VARCHAR(120)
);

CREATE TABLE IF NOT EXISTS audit_log(
  id BIGSERIAL PRIMARY KEY,
  table_name TEXT NOT NULL,
  operation TEXT NOT NULL,
  record_pk TEXT NOT NULL,
  actor_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  before_data JSONB,
  after_data JSONB,
  changed_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS monthly_employee_summary(
  employee_id UUID NOT NULL REFERENCES employees(user_id) ON DELETE CASCADE,
  month DATE NOT NULL,
  work_minutes INT NOT NULL DEFAULT 0,
  overtime_minutes INT NOT NULL DEFAULT 0,
  late_minutes INT NOT NULL DEFAULT 0,
  absence_days INT NOT NULL DEFAULT 0,
  wfh_minutes INT NOT NULL DEFAULT 0,
  onsite_minutes INT NOT NULL DEFAULT 0,
  permissions_count INT NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY(employee_id, month)
);

CREATE INDEX IF NOT EXISTS idx_notifications_recipient_unread ON notifications(recipient_user_id, is_read, created_at DESC);

-- Trigger: limit 2 devices
CREATE OR REPLACE FUNCTION trg_limit_two_devices()
RETURNS TRIGGER AS $$
DECLARE cnt INT;
BEGIN
  SELECT COUNT(*) INTO cnt FROM employee_allowed_devices WHERE employee_id = NEW.employee_id;
  IF cnt >= 2 THEN
    RAISE EXCEPTION 'Cannot add more than 2 allowed devices for employee %', NEW.employee_id USING ERRCODE='23514';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS limit_two_devices ON employee_allowed_devices;
CREATE TRIGGER limit_two_devices BEFORE INSERT ON employee_allowed_devices
FOR EACH ROW EXECUTE FUNCTION trg_limit_two_devices();

-- Settings helper
CREATE OR REPLACE FUNCTION get_setting_int(p_key TEXT, p_default INT)
RETURNS INT AS $$
DECLARE v INT;
BEGIN
  SELECT value::INT INTO v FROM system_settings WHERE key=p_key;
  RETURN COALESCE(v, p_default);
EXCEPTION WHEN others THEN
  RETURN p_default;
END;
$$ LANGUAGE plpgsql;

-- Trigger: break limit
CREATE OR REPLACE FUNCTION trg_enforce_break_limit()
RETURNS TRIGGER AS $$
DECLARE limit_min INT; total_min INT;
BEGIN
  limit_min := get_setting_int('break_limit_minutes', 60);
  IF NEW.end_at IS NOT NULL THEN
    NEW.minutes := GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (NEW.end_at - NEW.start_at))/60));
  END IF;

  SELECT COALESCE(SUM(minutes),0) INTO total_min FROM breaks
  WHERE session_id = NEW.session_id AND (TG_OP='INSERT' OR id <> NEW.id);

  total_min := total_min + COALESCE(NEW.minutes,0);
  IF total_min > limit_min THEN
    RAISE EXCEPTION 'Break limit exceeded. Limit=% min, Total=% min', limit_min, total_min USING ERRCODE='23514';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS enforce_break_limit ON breaks;
CREATE TRIGGER enforce_break_limit BEFORE INSERT OR UPDATE ON breaks
FOR EACH ROW EXECUTE FUNCTION trg_enforce_break_limit();

COMMIT;
