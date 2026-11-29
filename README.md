# EAV Rule Engine

**Business rules stored as data, executed inside PostgreSQL, on top of an Entity-Attribute-Value model.**

[فارسی](README.fa.md) · [Architecture](docs/architecture.md) · [DSL reference](docs/dsl-reference.md)

---

EAV gives you a flexible schema: new attributes need no migration. What it does not give you is a way to *compute* with that data. Every new figure ("active headcount per department", "net payroll per cost center", "allowances by family status and seniority") usually turns into new backend code and a new deployment.

This project adds a small rule engine next to the EAV table. A rule is a row in a table: it says which members to pick, how to compute a value for each member, how to group them, and where to write the result. The result is written back into the same EAV table, so one rule's output can be the next rule's input.

```text
 rules table ──► orchestrator ──► filter ──► per-member evaluator ──► group & aggregate ──► base.eav
                     ▲                                                                        │
                     └────────────────────── output becomes input ────────────────────────────┘
```

## Features

| Operation | What it computes per group | Rule formula example |
|---|---|---|
| `1` count | number of distinct matching members | – |
| `2` formula | sum of an arithmetic expression | `{base_salary} + {overtime_hours} * {overtime_rate} - {deduction}` |
| `3` case | sum of the first matching condition block | `({has_children}=yes,{years_of_service}$5-50)=>500 \|\| ({years_of_service}$10-50)=>200` |
| `4` min/max | sum of a per-member min or max | `min({overtime_hours},\|40\|)` |

- **Filter DSL** to select members: `{status}:active | {status}:paid_leave`
- **Temporal reads**: every computation runs over a time window (for example, one payroll month)
- **Manual override**: a row with `fix = 1` wins when the engine reads an attribute
- **Full or incremental runs**: all groups, or one group and a subset of rules
- **Pure SQL**: PL/pgSQL functions only, no extensions, PostgreSQL 16+

## Quick start

Requirements: Docker with Compose.

```bash
git clone https://github.com/mohammadreza18m/Rule-engine.git
cd Rule-engine

./scripts/run-demo.sh            # Linux / macOS
.\scripts\run-demo.ps1           # Windows PowerShell
```

The script starts PostgreSQL on port `5433`, loads the schema, fictional payroll data for January 2026, the engine and five rules, then runs the engine:

```text
== 2. Results per department ==
    department    | headcount | net_payroll | allowances | overtime_hours
------------------+-----------+-------------+------------+----------------
 dept.engineering | 2         | 12550       | 1000       | 50
 dept.operations  | 2         | 8530        | 500        | 70
 dept.sales       | 2         | 8550        | 500        | 20

== 3. Second-level result (computed from department.net_payroll) ==
   cost_center   | payroll_cost
-----------------+--------------
 cc.field        | 8530
 cc.headquarters | 21100
```

Use `--reset` / `-Reset` to recreate the database. Connect with any client: `postgres://rule_engine:rule_engine@localhost:5433/rule_engine`.

## Usage

```sql
-- all active rules, all groups, payroll month January 2026
SELECT * FROM var.fn_run_aggregation_rules(
    '2026-01-01T00:00:00Z', '2026-01-31T23:59:59Z');

-- one department, selected rules (incremental update)
SELECT * FROM var.fn_run_aggregation_rules(
    '2026-01-01T00:00:00Z', '2026-01-31T23:59:59Z',
    p_group_value  => 'dept.engineering',
    p_rule_row_ids => ARRAY[2]);
```

Adding a rule is an `INSERT`:

```sql
INSERT INTO var.eav_aggregation_rules
    (title, operation_type, group_attribute_rand_id, filter_composition, formula,
     target_entity_rand_id, target_attribute_rand_id, ord)
VALUES
    ('Net payroll per department', 2, 'employee.department', '{employee.status}:active',
     '{employee.base_salary} + {employee.overtime_hours} * {employee.overtime_rate} - {employee.deduction}',
     'entity.department', 'department.net_payroll', 20);
```

## Repository layout

```text
src/sql/        engine functions (the product)
demo/           schema, fictional payroll data, sample rules, demo script
scripts/        run-demo.sh / run-demo.ps1
docs/           architecture, DSL reference (EN / FA)
```

## Known limitations

The engine is deliberately small. Before using it on large data, read the [limitations section](docs/architecture.md#known-limitations): row-by-row evaluation, a "starts inside the window" time rule, no automatic dependency ordering between rules, and a minimal DSL.

## Background

Generalized from an engine used in a production system. All names and data in this repository are fictional.

## Authors

- Mohammadreza Abdollahpour
- Erfan Kiani
- Ali Adilipour

## License

[MIT](LICENSE)
