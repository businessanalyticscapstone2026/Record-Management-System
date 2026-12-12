-- Track the latest rejection reason and the number/date of resubmissions.
-- A resubmission is counted when an application moves from Rejected to Under Review.
ALTER TABLE public.applications
  ADD COLUMN IF NOT EXISTS rejection_reason TEXT,
  ADD COLUMN IF NOT EXISTS resubmission_count INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS resubmitted_at TIMESTAMPTZ;

UPDATE public.applications
SET resubmission_count = 0
WHERE resubmission_count IS NULL;
