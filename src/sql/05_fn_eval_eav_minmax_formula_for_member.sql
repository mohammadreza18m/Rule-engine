-- Min/Max evaluator (operation_type = 4)
--
--   min({attr_a},{attr_b},|0|)
--   max({attr_a},{attr_b})
--
-- Arguments are attributes ({attr} or a bare id) or constants (|n|).
-- A missing attribute value counts as 0.

CREATE OR REPLACE FUNCTION var.fn_eval_eav_minmax_formula_for_member(
    p_minmax_formula text,
    p_member_rand_id text,
    p_range_start    timestamptz,
    p_range_end      timestamptz,
    p_status         smallint DEFAULT 1
)
RETURNS numeric
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_clean_formula text;
    v_fn            text;
    v_args          text;
    v_part          text;
    v_attr_value    numeric;
    v_values        numeric[] := ARRAY[]::numeric[];
BEGIN
    IF p_minmax_formula IS NULL OR trim(p_minmax_formula) = '' THEN
        RETURN NULL;
    END IF;

    v_clean_formula := regexp_replace(p_minmax_formula, '\s+', '', 'g');

    IF lower(v_clean_formula) ~ '^min\(.+\)$' THEN
        v_fn := 'min';
    ELSIF lower(v_clean_formula) ~ '^max\(.+\)$' THEN
        v_fn := 'max';
    ELSE
        RAISE EXCEPTION 'Invalid min/max formula: %', p_minmax_formula;
    END IF;

    v_args := substring(v_clean_formula FROM '^[A-Za-z]{3}\((.*)\)$');

    FOR v_part IN
        SELECT trim(x)
        FROM regexp_split_to_table(v_args, ',') AS x
    LOOP
        IF v_part IS NULL OR v_part = '' THEN
            CONTINUE;
        END IF;

        IF v_part ~ '^\|[0-9]+(?:\.[0-9]+)?\|$' THEN
            v_attr_value := trim(both '|' FROM v_part)::numeric;
        ELSE
            v_attr_value := var.fn_eav_current_value(
                trim(both '{}' FROM v_part), p_member_rand_id,
                p_range_start, p_range_end, p_status, true
            )::numeric;
        END IF;

        v_values := array_append(v_values, COALESCE(v_attr_value, 0));
    END LOOP;

    IF cardinality(v_values) = 0 THEN
        RETURN NULL;
    END IF;

    IF v_fn = 'min' THEN
        RETURN (SELECT MIN(x) FROM unnest(v_values) AS x);
    END IF;

    RETURN (SELECT MAX(x) FROM unnest(v_values) AS x);
END;
$$;
