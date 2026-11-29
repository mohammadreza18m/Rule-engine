-- Filter DSL
--
--   {attr_a}:value1,{attr_b}:value2 | {attr_c}:value3
--
--   ','  -> AND between conditions inside a group
--   '|'  -> OR between groups
--   An empty filter matches every member.
--
-- The filter compares against the member's current value WITHOUT a time
-- window (the range parameters are accepted but intentionally not applied).

CREATE OR REPLACE FUNCTION var.fn_eav_member_matches_filter_group(
    p_member_rand_id text,
    p_filter_group   text,
    p_range_start    timestamptz,
    p_range_end      timestamptz,
    p_status         smallint DEFAULT 1
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_part         text;
    v_attr_rand_id text;
    v_expected     text;
    v_actual       text;
BEGIN
    IF p_filter_group IS NULL OR trim(p_filter_group) = '' THEN
        RETURN true;
    END IF;

    FOR v_part IN
        SELECT trim(x)
        FROM regexp_split_to_table(p_filter_group, ',') AS x
    LOOP
        v_attr_rand_id := trim(split_part(v_part, ':', 1));
        v_attr_rand_id := trim(both '{}' FROM v_attr_rand_id);

        v_expected := trim(substr(v_part, strpos(v_part, ':') + 1));
        v_expected := trim(both '"' FROM v_expected);
        v_expected := trim(both '''' FROM v_expected);
        v_expected := trim(both '{}' FROM v_expected);

        v_actual := var.fn_eav_current_value(
            v_attr_rand_id, p_member_rand_id, NULL, NULL, p_status, false
        );

        IF v_actual IS NULL OR v_actual <> v_expected THEN
            RETURN false;
        END IF;
    END LOOP;

    RETURN true;
END;
$$;


CREATE OR REPLACE FUNCTION var.fn_eav_member_matches_filter(
    p_member_rand_id     text,
    p_filter_composition text,
    p_range_start        timestamptz,
    p_range_end          timestamptz,
    p_status             smallint DEFAULT 1
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_group text;
BEGIN
    IF p_filter_composition IS NULL OR trim(p_filter_composition) = '' THEN
        RETURN true;
    END IF;

    FOR v_group IN
        SELECT trim(x)
        FROM regexp_split_to_table(p_filter_composition, '\|') AS x
    LOOP
        IF var.fn_eav_member_matches_filter_group(
            p_member_rand_id, v_group, p_range_start, p_range_end, p_status
        ) THEN
            RETURN true;
        END IF;
    END LOOP;

    RETURN false;
END;
$$;
