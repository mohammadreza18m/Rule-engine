-- Fictional demo data: monthly payroll inputs for January 2026.
-- Employees belong to departments; departments belong to cost centers.
-- All rows are inputs of the January period (start_time 2026-01-01) unless stated otherwise.

INSERT INTO base.eav (entity_rand_id, attribute_rand_id, member_rand_id, value, start_time)
SELECT 'entity.employee', a.attr, a.member, to_jsonb(ARRAY[a.val]), '2026-01-01T00:00:00Z'
FROM (VALUES
    -- member, attribute,                    value
    ('e01', 'employee.department',       'dept.engineering'),
    ('e01', 'employee.status',           'active'),
    ('e01', 'employee.base_salary',      '5000'),
    ('e01', 'employee.overtime_hours',   '10'),
    ('e01', 'employee.overtime_rate',    '30'),
    ('e01', 'employee.deduction',        '200'),
    ('e01', 'employee.has_children',     'yes'),
    ('e01', 'employee.years_of_service', '6'),

    ('e02', 'employee.department',       'dept.engineering'),
    ('e02', 'employee.status',           'active'),
    ('e02', 'employee.base_salary',      '6000'),
    ('e02', 'employee.overtime_hours',   '50'),
    ('e02', 'employee.overtime_rate',    '35'),
    ('e02', 'employee.deduction',        '300'),
    ('e02', 'employee.has_children',     'no'),
    ('e02', 'employee.years_of_service', '12'),

    -- on paid leave: not in headcount or payroll, but still receives allowances
    ('e03', 'employee.department',       'dept.engineering'),
    ('e03', 'employee.status',           'paid_leave'),
    ('e03', 'employee.base_salary',      '4500'),
    ('e03', 'employee.overtime_hours',   '0'),
    ('e03', 'employee.overtime_rate',    '28'),
    ('e03', 'employee.deduction',        '100'),
    ('e03', 'employee.has_children',     'yes'),
    ('e03', 'employee.years_of_service', '3'),

    ('e04', 'employee.department',       'dept.sales'),
    ('e04', 'employee.status',           'active'),
    ('e04', 'employee.base_salary',      '4000'),
    ('e04', 'employee.overtime_hours',   '20'),
    ('e04', 'employee.overtime_rate',    '25'),
    ('e04', 'employee.deduction',        '150'),
    ('e04', 'employee.has_children',     'no'),
    ('e04', 'employee.years_of_service', '2'),

    -- base salary is overridden by HR (see below); no overtime recorded
    ('e05', 'employee.department',       'dept.sales'),
    ('e05', 'employee.status',           'active'),
    ('e05', 'employee.base_salary',      '3800'),
    ('e05', 'employee.overtime_rate',    '24'),
    ('e05', 'employee.deduction',        '0'),
    ('e05', 'employee.has_children',     'yes'),
    ('e05', 'employee.years_of_service', '8'),

    ('e06', 'employee.department',       'dept.operations'),
    ('e06', 'employee.status',           'active'),
    ('e06', 'employee.base_salary',      '3500'),
    ('e06', 'employee.overtime_hours',   '45'),
    ('e06', 'employee.overtime_rate',    '22'),
    ('e06', 'employee.deduction',        '100'),
    ('e06', 'employee.has_children',     'yes'),
    ('e06', 'employee.years_of_service', '15'),

    ('e07', 'employee.department',       'dept.operations'),
    ('e07', 'employee.status',           'active'),
    ('e07', 'employee.base_salary',      '3700'),
    ('e07', 'employee.overtime_hours',   '30'),
    ('e07', 'employee.overtime_rate',    '23'),
    ('e07', 'employee.deduction',        '250'),
    ('e07', 'employee.has_children',     'no'),
    ('e07', 'employee.years_of_service', '1')
) AS a(member, attr, val);

-- e05: HR override of base salary (fix = 1 wins over the normal row)
INSERT INTO base.eav (entity_rand_id, attribute_rand_id, member_rand_id, value, start_time, fix)
VALUES ('entity.employee', 'employee.base_salary', 'e05', '["4200"]', '2026-01-01T00:00:00Z', 1);

-- e08: only has inputs from the December period, so it is not part of the January run
INSERT INTO base.eav (entity_rand_id, attribute_rand_id, member_rand_id, value, start_time)
VALUES
    ('entity.employee', 'employee.department',  'e08', '["dept.operations"]', '2025-12-01T00:00:00Z'),
    ('entity.employee', 'employee.status',      'e08', '["active"]',          '2025-12-01T00:00:00Z'),
    ('entity.employee', 'employee.base_salary', 'e08', '["9999"]',            '2025-12-01T00:00:00Z');

-- Departments belong to cost centers (used by the second-level rule)
INSERT INTO base.eav (entity_rand_id, attribute_rand_id, member_rand_id, value, start_time)
VALUES
    ('entity.department', 'department.cost_center', 'dept.engineering', '["cc.headquarters"]', '2026-01-01T00:00:00Z'),
    ('entity.department', 'department.cost_center', 'dept.sales',       '["cc.headquarters"]', '2026-01-01T00:00:00Z'),
    ('entity.department', 'department.cost_center', 'dept.operations',  '["cc.field"]',        '2026-01-01T00:00:00Z');
