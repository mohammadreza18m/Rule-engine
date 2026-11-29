-- var.fn_eav_current_value
--
-- Returns the "current" value (value ->> 0) of one attribute for one member.
--
-- When several rows exist, the winner is chosen by:
--   1. fix = 1 first (manual override)
--   2. open-ended rows (end_time IS NULL)
--   3. latest end_time, then latest start_time, then latest row_id
--
-- p_range_start / p_range_end: when NULL, no time window is applied.
-- Otherwise a row qualifies only if start_time is inside the window and
-- end_time is NULL or also inside the window.
--
-- p_numeric_only: ignore rows whose value is not a valid numeric.

CREATE OR REPLACE FUNCTION var.fn_eav_current_value(
    p_attribute_rand_id text,
    p_member_rand_id    text,
    p_range_start       timestamptz DEFAULT NULL,
    p_range_end         timestamptz DEFAULT NULL,
    p_status            smallint    DEFAULT 1,
    p_numeric_only      boolean     DEFAULT false
)
RETURNS text
LANGUAGE sql
STABLE
AS $$
    SELECT e.value ->> 0
    FROM base.eav e
    WHERE e.attribute_rand_id = p_attribute_rand_id
      AND e.member_rand_id = p_member_rand_id
      AND e.status = p_status
      AND (NOT p_numeric_only OR pg_input_is_valid(e.value ->> 0, 'numeric'))
      AND (
            p_range_start IS NULL
            OR (
                e.start_time >= p_range_start
                AND e.start_time <= p_range_end
                AND (
                      e.end_time IS NULL
                      OR (e.end_time >= p_range_start AND e.end_time <= p_range_end)
                    )
            )
          )
    ORDER BY
        (COALESCE(e.fix, 0) = 1) DESC,
        (e.end_time IS NULL) DESC,
        e.end_time DESC NULLS FIRST,
        e.start_time DESC,
        e.row_id DESC
    LIMIT 1
$$;
