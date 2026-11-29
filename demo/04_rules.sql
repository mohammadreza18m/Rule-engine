-- One rule per operation type, plus a second-level rule that reads the
-- output of an earlier rule (closed loop: output is input for the next rule).

INSERT INTO var.eav_aggregation_rules
    (row_id, title, operation_type, group_attribute_rand_id, filter_composition, formula,
     target_entity_rand_id, target_attribute_rand_id, ord)
VALUES
    (1, 'Active headcount per department', 1,
     'employee.department', '{employee.status}:active', NULL,
     'entity.department', 'department.headcount', 10),

    (2, 'Net payroll per department', 2,
     'employee.department', '{employee.status}:active',
     '{employee.base_salary} + {employee.overtime_hours} * {employee.overtime_rate} - {employee.deduction}',
     'entity.department', 'department.net_payroll', 20),

    (3, 'Family and seniority allowances per department', 3,
     'employee.department', '{employee.status}:active | {employee.status}:paid_leave',
     '({employee.has_children}=yes,{employee.years_of_service}$5-50)=>500 || ({employee.has_children}=yes)=>300 || ({employee.years_of_service}$10-50)=>200',
     'entity.department', 'department.allowances', 30),

    (4, 'Payable overtime hours per department (capped at 40 per employee)', 4,
     'employee.department', '{employee.status}:active',
     'min({employee.overtime_hours},|40|)',
     'entity.department', 'department.payable_overtime_hours', 40),

    (5, 'Payroll cost per cost center', 2,
     'department.cost_center', NULL,
     '{department.net_payroll}',
     'entity.cost_center', 'cost_center.payroll_cost', 50);

SELECT setval(pg_get_serial_sequence('var.eav_aggregation_rules', 'row_id'), 5);
