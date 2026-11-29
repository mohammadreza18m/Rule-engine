-- Case formula evaluator (operation_type = 3)
--
--   ({attr_a}=1,{attr_b}$10-20)=>200 || ({attr_c}=yes)=>50
--
--   '||'          -> separates blocks; the first matching block wins
--   ','           -> AND between conditions inside a block
--   {attr}=value  -> text equality
--   {attr}$a-b    -> numeric range, a <= value <= b (non-negative bounds)
--
-- Returns NULL when no block matches, so the member is left out of the sum.

CREATE OR REPLACE FUNCTION var.fn_eval_eav_case_formula_for_member(
    p_case_formula   text,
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
    v_block        text;
    v_conditions   text;
    v_result_text  text;
    v_part         text;
    v_attr_rand_id text;
    v_expected     text;
    v_actual       text;
    v_min          numeric;
    v_max          numeric;
    v_actual_num   numeric;
    v_ok           boolean;
BEGIN
    IF p_case_formula IS NULL OR trim(p_case_formula) = '' THEN
        RETURN NULL;
    END IF;

    FOR v_block IN
        SELECT trim(x)
        FROM regexp_split_to_table(p_case_formula, '\|\|') AS x
    LOOP
        v_conditions  := substring(v_block FROM '^\((.*)\)[[:space:]]*=>');
        v_result_text := substring(v_block FROM '=>[[:space:]]*([0-9]+[.]?[0-9]*)[[:space:]]*$');

        IF v_conditions IS NULL OR v_result_text IS NULL THEN
            RAISE EXCEPTION 'Invalid case formula block: %', v_block;
        END IF;

        v_ok := true;

        FOR v_part IN
            SELECT trim(x)
            FROM regexp_split_to_table(v_conditions, ',') AS x
        LOOP
            IF strpos(v_part, '$') > 0 THEN
                v_attr_rand_id := trim(both '{}' FROM trim(split_part(v_part, '$', 1)));
                v_min := split_part(split_part(v_part, '$', 2), '-', 1)::numeric;
                v_max := split_part(split_part(v_part, '$', 2), '-', 2)::numeric;

                v_actual_num := var.fn_eav_current_value(
                    v_attr_rand_id, p_member_rand_id,
                    p_range_start, p_range_end, p_status, true
                )::numeric;

                IF v_actual_num IS NULL OR v_actual_num < v_min OR v_actual_num > v_max THEN
                    v_ok := false;
                    EXIT;
                END IF;

            ELSIF strpos(v_part, '=') > 0 THEN
                v_attr_rand_id := trim(both '{}' FROM trim(split_part(v_part, '=', 1)));

                v_expected := trim(substr(v_part, strpos(v_part, '=') + 1));
                v_expected := trim(both '"' FROM v_expected);
                v_expected := trim(both '''' FROM v_expected);
                v_expected := trim(both '{}' FROM v_expected);

                v_actual := var.fn_eav_current_value(
                    v_attr_rand_id, p_member_rand_id,
                    p_range_start, p_range_end, p_status, false
                );

                IF v_actual IS NULL OR v_actual <> v_expected THEN
                    v_ok := false;
                    EXIT;
                END IF;

            ELSE
                RAISE EXCEPTION 'Invalid condition part: %', v_part;
            END IF;
        END LOOP;

        IF v_ok THEN
            RETURN v_result_text::numeric;
        END IF;
    END LOOP;

    RETURN NULL;
END;
$$;
