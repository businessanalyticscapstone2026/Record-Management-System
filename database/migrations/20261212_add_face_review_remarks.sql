-- Add reviewer remarks to the existing OSCA face-verification review record.
ALTER TABLE public.face_verifications
  ADD COLUMN IF NOT EXISTS staff_review_remarks TEXT;
