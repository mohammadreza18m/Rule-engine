-- Runs the engine on the demo data (payroll period January 2026) and prints the results.
-- Safe to run repeatedly.

\set QUIET on
\pset footer off
SET client_min_messages = warning;
\set range_start '''2026-01-01T00:00:00Z'''
\set range_end   '''2026-01-31T23:59:59Z'''

-- Reset the incremental-update row from a previous run
DELETE FROM base.eav WHERE rand_id = 'demo-update-e02';

\echo
\echo '== 1. Full run: all rules, all groups =='
SELECT * FROM var.fn_run_aggregation_rules(:range_start, :range_end);

\echo
\echo '== 2. Results per department =='
SELECT
    e.member_rand_id                                                                         AS department,
    max(e.value ->> 0) FILTER (WHERE e.attribute_rand_id = 'department.headcount')           AS headcount,
    max(e.value ->> 0) FILTER (WHERE e.attribute_rand_id = 'department.net_payroll')         AS net_payroll,
    max(e.value ->> 0) FILTER (WHERE e.attribute_rand_id = 'department.allowances')          AS allowances,
    max(e.value ->> 0) FILTER (WHERE e.attribute_rand_id = 'department.payable_overtime_hours') AS overtime_hours
FROM base.eav e
WHERE e.entity_rand_id = 'entity.department'
  AND e.cr_by_id = 'rule-engine'
GROUP BY e.member_rand_id
ORDER BY e.member_rand_id;

\echo
\echo '== 3. Second-level result (computed from department.net_payroll) =='
SELECT e.member_rand_id AS cost_center, e.value ->> 0 AS payroll_cost
FROM base.eav e
WHERE e.attribute_rand_id = 'cost_center.payroll_cost'
ORDER BY 1;

\echo
\echo '== 4. Incremental update: e02 gets a 1300 deduction; recompute only dept.engineering, then cc.headquarters =='
INSERT INTO base.eav (rand_id, entity_rand_id, attribute_rand_id, member_rand_id, value, start_time)
VALUES ('demo-update-e02', 'entity.employee', 'employee.deduction', 'e02', '["1300"]', '2026-01-15T00:00:00Z');

SELECT * FROM var.fn_run_aggregation_rules(:range_start, :range_end, 'dept.engineering', ARRAY[2]::bigint[]);
SELECT * FROM var.fn_run_aggregation_rules(:range_start, :range_end, 'cc.headquarters', ARRAY[5]::bigint[]);

SELECT e.member_rand_id AS member, e.attribute_rand_id AS attribute, e.value ->> 0 AS value
FROM base.eav e
WHERE e.attribute_rand_id IN ('department.net_payroll', 'cost_center.payroll_cost')
ORDER BY e.attribute_rand_id DESC, e.member_rand_id;
