-- Guarantee that one nonblank OSCA control number belongs to only one applicant.
-- This preflight deliberately stops instead of changing any existing queue rows.
DO $$
DECLARE
  duplicate_group_count INTEGER;
BEGIN
  SELECT COUNT(*)
    INTO duplicate_group_count
  FROM (
    SELECT LOWER(BTRIM(control_no)) AS normalized_control_no
    FROM public.id_maker_queue
    WHERE control_no IS NOT NULL
      AND BTRIM(control_no) <> ''
    GROUP BY LOWER(BTRIM(control_no))
    HAVING COUNT(*) > 1
  ) AS duplicate_groups;

  IF duplicate_group_count > 0 THEN
    RAISE EXCEPTION
      'Cannot add ID Maker control-number uniqueness: % duplicate control number group(s) already exist. Review and resolve those records before rerunning this migration.',
      duplicate_group_count;
  END IF;
END
$$;

-- Compare trimmed values without changing the value stored or displayed.
-- Case and outer whitespace differences are treated as duplicates.
CREATE UNIQUE INDEX IF NOT EXISTS id_maker_queue_control_no_unique_idx
  ON public.id_maker_queue (LOWER(BTRIM(control_no)))
  WHERE control_no IS NOT NULL
    AND BTRIM(control_no) <> '';
