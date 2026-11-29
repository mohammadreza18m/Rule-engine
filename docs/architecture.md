# Architecture

[فارسی](architecture.fa.md)

## Data model

Everything lives in one EAV table, `base.eav`. A row says: *for this member, attribute X had value Y during this time*.

| Column | Meaning |
|---|---|
| `entity_rand_id` | kind of thing (`entity.employee`, `entity.department`, …) |
| `attribute_rand_id` | attribute (`employee.base_salary`, `department.net_payroll`, …) |
| `member_rand_id` | the instance the value belongs to (`e01`, `dept.sales`, …) |
| `value` | JSON array; the scalar is `value ->> 0` |
| `start_time`, `end_time` | validity period; `end_time IS NULL` means still valid |
| `status` | `1` = active row |
| `fix` | `1` = manual override; wins when the engine reads the attribute |

Rules live in `var.eav_aggregation_rules`:

| Column | Meaning |
|---|---|
| `operation_type` | `1` count, `2` formula, `3` case, `4` min/max |
| `group_attribute_rand_id` | attribute whose **value** is the group key (e.g. `employee.department` → `dept.sales`) |
| `filter_composition` | Filter DSL that selects members; empty = all |
| `formula` | DSL expression evaluated per member (types 2–4) |
| `target_entity_rand_id`, `target_attribute_rand_id` | where the result is written |
| `ord` | execution order |
| `status` | only `1` is executed |

### The group key becomes the member

On input, `member_rand_id` is the individual (an employee) and the group attribute's value is the group (a department). On output, the group becomes the member:

```text
input : attribute = employee.department    member = e01               value = ["dept.engineering"]
output: attribute = department.net_payroll member = dept.engineering  value = [12550]
```

Because output rows have the same shape as input rows, a later rule can group departments by `department.cost_center` and read `department.net_payroll` like any other attribute. The demo does exactly that (rule 5).

## Layers

```mermaid
flowchart TD
    rules[(var.eav_aggregation_rules)] --> run[fn_run_aggregation_rules]
    run --> filter[fn_eav_member_matches_filter]
    filter --> filterGroup[fn_eav_member_matches_filter_group]
    run -->|type 2| formula[fn_eval_eav_formula_for_member]
    run -->|type 3| caseEval[fn_eval_eav_case_formula_for_member]
    run -->|type 4| minmax[fn_eval_eav_minmax_formula_for_member]
    filterGroup --> current[fn_eav_current_value]
    formula --> current
    caseEval --> current
    minmax --> current
    current --> eav[(base.eav)]
    run -->|delete and insert results| eav
```

| Layer | Function | Responsibility |
|---|---|---|
| Read | `fn_eav_current_value` | the single place that decides which row is "the" value of an attribute |
| Filter | `fn_eav_member_matches_filter`, `…_filter_group` | parse the Filter DSL; OR between groups, AND inside a group |
| Evaluate | `fn_eval_eav_formula_for_member`, `…_case_…`, `…_minmax_…` | compute one number for one member |
| Orchestrate | `fn_run_aggregation_rules` | loop over rules, pick candidates, aggregate per group, persist |

## Execution pipeline

For each active rule, in `ord` order:

1. **Candidates**: rows of `group_attribute_rand_id` inside the time window, with a non-empty group value, whose member passes the filter. Optionally restricted to one group.
2. **Per-member value**: `1` for counting, otherwise the evaluator's result.
3. **Aggregate per group**: `COUNT(DISTINCT member)` for type 1, `GREATEST(SUM(value), 0)` for types 2–4. Members whose value is `NULL` are skipped.
4. **Persist**: delete existing target rows for the recomputed groups, insert the new ones with `start_time`/`end_time` equal to the window, and stamp `up` on the rule.
5. **Report**: one row per rule with `tmp_rows`, `deleted_rows`, `inserted_rows`.

Everything runs in the caller's transaction, so a failing rule rolls back the whole run.

## Reading a value: window and priority

`fn_eav_current_value` picks one row per (attribute, member):

1. `fix = 1` first
2. open-ended rows (`end_time IS NULL`)
3. latest `end_time`, then latest `start_time`, then latest `row_id`

The time window is applied by evaluators and candidate selection, but **not** by the filter (see limitations). Numeric evaluators also skip rows whose value is not a valid number.

### What `fix` does and does not do

`fix = 1` makes a row win when the engine *reads* an attribute. In the demo, employee `e05` has a base salary of 3800 and an HR override of 4200; the engine uses 4200.

`fix` does **not** protect the engine's *outputs*: a target row is always replaced when its group is recomputed.

## Missing values

| Evaluator | Missing attribute |
|---|---|
| formula (2) | treated as `0` (employee `e05` has no overtime row, so overtime pay is 0) |
| min/max (4) | treated as `0` |
| case (3) | condition fails; if no block matches the member contributes nothing |

Division by zero in a formula yields `0`. Negative group sums are floored at `0`.

## Incremental runs

```sql
SELECT * FROM var.fn_run_aggregation_rules(
    p_range_start, p_range_end,
    p_group_value  => 'dept.engineering',
    p_rule_row_ids => ARRAY[2]);
```

Only candidates whose group value is `dept.engineering` are evaluated, and only that group's target row is replaced. Dependent rules are not re-run automatically; in the demo, rule 5 is re-run for `cc.headquarters` explicitly.

## Known limitations

- **Row-by-row evaluation.** Each member triggers one function call per rule and one lookup per referenced attribute. Fine for thousands of members per run; for millions, push the window filter into set-based SQL or precompute current values.
- **"Starts inside the window" time rule.** A row qualifies only if `start_time` is inside the window and `end_time` is `NULL` or inside the window. This fits period-based inputs (each payroll month has its own rows), but a long-running record that started before the window is *not* picked up. In the demo, employee `e08` only has December rows and is left out of January. An overlap rule (`start < window_end AND (end IS NULL OR end > window_start)`) is the natural alternative.
- **Filter ignores the window.** The filter reads the latest value regardless of time, while evaluators use the window.
- **Stale groups.** If a group produces no result in a run, its previous target row is kept.
- **No dependency graph.** Rules run in `ord` order; it is up to the author to order a rule after the rules it reads from.
- **Minimal DSL.** Filters support equality only; case ranges are non-negative; case results are non-negative constants; attribute ids must not contain `: , | $ = { }`.
- **Single scalar values.** Only `value ->> 0` is used.
