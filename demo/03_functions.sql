-- Loads the engine functions from src/sql (mounted at /rule-engine/sql).

\i /rule-engine/sql/01_fn_eav_current_value.sql
\i /rule-engine/sql/02_fn_eav_member_matches_filter.sql
\i /rule-engine/sql/03_fn_eval_eav_formula_for_member.sql
\i /rule-engine/sql/04_fn_eval_eav_case_formula_for_member.sql
\i /rule-engine/sql/05_fn_eval_eav_minmax_formula_for_member.sql
\i /rule-engine/sql/06_fn_run_aggregation_rules.sql
