-- Separate registration, residence/location, and condition/life classifications.
-- These fields are intentionally independent so multiple characteristics can coexist.
ALTER TABLE public.applications
  ADD COLUMN IF NOT EXISTS registration_status TEXT,
  ADD COLUMN IF NOT EXISTS location_status TEXT,
  ADD COLUMN IF NOT EXISTS condition_status TEXT;

-- Migrate existing single-value Remarks into the appropriate independent field.
UPDATE public.applications
SET registration_status = CASE
  WHEN LOWER(TRIM(COALESCE(remarks, ''))) = 'registered' THEN 'Registered'
  WHEN LOWER(TRIM(COALESCE(remarks, ''))) IN ('non-registered', 'not registered') THEN 'Not Registered'
  ELSE registration_status
END,
location_status = CASE
  WHEN LOWER(TRIM(COALESCE(remarks, ''))) IN ('transferred', 'transferred out') THEN 'Transferred'
  WHEN LOWER(TRIM(COALESCE(remarks, ''))) IN ('unlocated', 'not located') THEN 'Unlocated'
  ELSE location_status
END,
condition_status = CASE
  WHEN LOWER(TRIM(COALESCE(remarks, ''))) IN ('bedridden', 'bed ridden') THEN 'Bedridden'
  WHEN LOWER(TRIM(COALESCE(remarks, ''))) IN ('deceased', 'dead') THEN 'Deceased'
  ELSE condition_status
END
WHERE remarks IS NOT NULL;

-- Preserve the legacy Remarks column for historical compatibility.
