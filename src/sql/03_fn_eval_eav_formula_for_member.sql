-- Arithmetic formula evaluator (operation_type = 2)
--
--   ({attr_x} * {attr_y}) / |10|
--
--   {attr}   -> current numeric value of the attribute (missing -> 0)
--   |n|      -> numeric constant
--   + - * / ( )
--
-- The expression is rebuilt only from validated tokens (numbers and operators),
-- then evaluated with EXECUTE. Division by zero yields 0.

CREATE OR REPLACE FUNCTION var.fn_eval_eav_formula_for_member(
    p_formula        text,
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
    v_token         text;
    v_expr          text := '';
    v_token_concat  text := '';
    v_attr_value    numeric;
    v_result        numeric;
    m               text[];
BEGIN
    v_clean_formula := regexp_replace(p_formula, '\s+', '', 'g');

    IF v_clean_formula IS NULL OR v_clean_formula = '' THEN
        RETURN NULL;
    END IF;

    FOR m IN
        SELECT regexp_matches(
            v_clean_formula,
            '\{[^}]+\}|\|[0-9]+(?:\.[0-9]+)?\||[+\-*/()]',
            'g'
        )
    LOOP
        v_token := m[1];
        v_token_concat := v_token_concat || v_token;

        IF v_token ~ '^\|[0-9]+(?:\.[0-9]+)?\|$' THEN
            v_expr := v_expr || '(' || trim(both '|' FROM v_token) || '::numeric)';

        ELSIF v_token ~ '^\{[^}]+\}$' THEN
            v_attr_value := COALESCE(
                var.fn_eav_current_value(
                    trim(both '{}' FROM v_token), p_member_rand_id,
                    p_range_start, p_range_end, p_status, true
                )::numeric,
                0
            );
            v_expr := v_expr || '(' || v_attr_value::text || '::numeric)';

        ELSIF v_token ~ '^[+\-*/()]$' THEN
            v_expr := v_expr || v_token;

        ELSE
            RAISE EXCEPTION 'Invalid token in formula: %', v_token;
        END IF;
    END LOOP;

    IF v_token_concat <> v_clean_formula THEN
        RAISE EXCEPTION 'Invalid formula: %, parsed: %', p_formula, v_token_concat;
    END IF;

    BEGIN
        EXECUTE 'SELECT (' || v_expr || ')::numeric' INTO v_result;
    EXCEPTION
        WHEN division_by_zero THEN
            v_result := 0;
    END;

    RETURN v_result;
END;
$$;
