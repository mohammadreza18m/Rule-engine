-- var.fn_run_aggregation_rules
--
-- Runs the active rules of var.eav_aggregation_rules (ordered by ord, row_id)
-- and writes one aggregated EAV row per group into base.eav.
--
--   p_range_start / p_range_end : time window for reading inputs and the
--                                 validity of the written rows
--   p_group_value               : NULL = all groups, otherwise only this group
--   p_rule_row_ids              : NULL or empty = all active rules
--
-- operation_type:
--   1 = COUNT(DISTINCT member)
--   2 = SUM(arithmetic formula)
--   3 = SUM(case formula)
--   4 = SUM(min/max formula)
-- Sums (types 2-4) are floored at 0.
--
-- For each rule, existing target rows of the recomputed groups are deleted and
-- replaced. Groups that produce no result keep their previous value.

CREATE OR REPLACE FUNCTION var.fn_run_aggregation_rules(
    p_range_start  timestamptz,
    p_range_end    timestamptz,
    p_group_value  text     DEFAULT NULL,
    p_rule_row_ids bigint[] DEFAULT NULL,
    p_status       smallint DEFAULT 1
)
RETURNS TABLE(
    rule_row_id    bigint,
    operation_type smallint,
    tmp_rows       bigint,
    deleted_rows   bigint,
    inserted_rows  bigint
)
LANGUAGE plpgsql
VOLATILE
AS $$
DECLARE
    r record;
BEGIN
    IF p_range_start IS NULL OR p_range_end IS NULL OR p_range_end < p_range_start THEN
        RAISE EXCEPTION 'Invalid range: % - %', p_range_start, p_range_end;
    END IF;

    FOR r IN
        SELECT ru.*
        FROM var.eav_aggregation_rules ru
        WHERE ru.status = 1
          AND (
                p_rule_row_ids IS NULL
                OR cardinality(p_rule_row_ids) = 0
                OR ru.row_id = ANY(p_rule_row_ids)
              )
        ORDER BY ru.ord ASC NULLS LAST, ru.row_id
    LOOP
        rule_row_id    := r.row_id;
        operation_type := r.operation_type;
        tmp_rows       := 0;
        deleted_rows   := 0;
        inserted_rows  := 0;

        IF r.operation_type NOT IN (1, 2, 3, 4) THEN
            RAISE EXCEPTION 'Invalid operation_type % in rule row_id %', r.operation_type, r.row_id;
        END IF;

        IF r.operation_type <> 1 AND (r.formula IS NULL OR trim(r.formula) = '') THEN
            RAISE EXCEPTION 'Formula is required for rule row_id %', r.row_id;
        END IF;

        DROP TABLE IF EXISTS tmp_rule_calc;

        CREATE TEMP TABLE tmp_rule_calc ON COMMIT DROP AS
        WITH candidates AS (
            SELECT DISTINCT
                ge.member_rand_id,
                ge.value ->> 0 AS group_value
            FROM base.eav ge
            WHERE ge.attribute_rand_id = r.group_attribute_rand_id
              AND (p_group_value IS NULL OR ge.value ->> 0 = p_group_value)
              AND ge.status = p_status
              AND COALESCE(ge.value ->> 0, '') <> ''
              AND COALESCE(ge.member_rand_id, '') <> ''
              AND ge.start_time >= p_range_start
              AND ge.start_time <= p_range_end
              AND (
                    ge.end_time IS NULL
                    OR (ge.end_time >= p_range_start AND ge.end_time <= p_range_end)
                  )
              AND var.fn_eav_member_matches_filter(
                    ge.member_rand_id, r.filter_composition,
                    p_range_start, p_range_end, p_status
                  )
        ),
        member_values AS (
            SELECT
                c.group_value,
                c.member_rand_id,
                CASE r.operation_type
                    WHEN 1 THEN 1::numeric
                    WHEN 2 THEN var.fn_eval_eav_formula_for_member(
                                    r.formula, c.member_rand_id, p_range_start, p_range_end, p_status)
                    WHEN 3 THEN var.fn_eval_eav_case_formula_for_member(
                                    r.formula, c.member_rand_id, p_range_start, p_range_end, p_status)
                    WHEN 4 THEN var.fn_eval_eav_minmax_formula_for_member(
                                    r.formula, c.member_rand_id, p_range_start, p_range_end, p_status)
                END AS member_value
            FROM candidates c
        )
        SELECT
            gen_random_uuid()::text     AS rand_id,
            r.target_entity_rand_id     AS entity_rand_id,
            r.target_attribute_rand_id  AS attribute_rand_id,
            to_jsonb(ARRAY[
                CASE
                    WHEN r.operation_type = 1 THEN COUNT(DISTINCT mv.member_rand_id)::numeric
                    ELSE GREATEST(SUM(mv.member_value), 0)
                END
            ])                          AS value,
            p_range_start               AS start_time,
            p_range_end                 AS end_time,
            mv.group_value              AS member_rand_id,
            p_status                    AS status,
            now()                       AS cr,
            'rule-engine'::text         AS cr_by_id,
            1                           AS rev_seq,
            now()                       AS up,
            'rule-engine'::text         AS st_by_id
        FROM member_values mv
        WHERE mv.member_value IS NOT NULL
        GROUP BY mv.group_value;

        SELECT COUNT(*) INTO tmp_rows FROM tmp_rule_calc;

        IF tmp_rows > 0 THEN
            DELETE FROM base.eav e
            WHERE e.entity_rand_id = r.target_entity_rand_id
              AND e.attribute_rand_id = r.target_attribute_rand_id
              AND e.status = p_status
              AND EXISTS (
                    SELECT 1
                    FROM tmp_rule_calc c
                    WHERE c.member_rand_id = e.member_rand_id
                  );

            GET DIAGNOSTICS deleted_rows = ROW_COUNT;

            INSERT INTO base.eav (
                rand_id, entity_rand_id, attribute_rand_id, value,
                start_time, end_time, member_rand_id, status,
                cr, cr_by_id, rev_seq, up, st_by_id
            )
            SELECT
                c.rand_id, c.entity_rand_id, c.attribute_rand_id, c.value,
                c.start_time, c.end_time, c.member_rand_id, c.status,
                c.cr, c.cr_by_id, c.rev_seq, c.up, c.st_by_id
            FROM tmp_rule_calc c;

            GET DIAGNOSTICS inserted_rows = ROW_COUNT;

            UPDATE var.eav_aggregation_rules ru
            SET up = now()
            WHERE ru.row_id = r.row_id;
        END IF;

        RETURN NEXT;
    END LOOP;
END;
$$;
