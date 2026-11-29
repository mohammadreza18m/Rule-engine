# DSL reference

Four small expression languages, all stored as text in `var.eav_aggregation_rules`. Whitespace is ignored except where noted. Attribute ids go inside `{ }` and must not contain `: , | $ = { }`.

## Filter (`filter_composition`)

Selects which members take part in a rule.

```text
{attr}:value                     equality
{a}:x,{b}:y                      AND
{a}:x | {b}:y                    OR
{a}:x,{b}:y | {c}:z              (a AND b) OR c
```

- Empty or `NULL` matches every member.
- Values are compared as text against the member's current value (`fix` first, then latest). Surrounding quotes are stripped: `{a}:"x"` equals `{a}:x`.
- The time window is not applied to filters.

Demo: `{employee.status}:active | {employee.status}:paid_leave` keeps active employees and employees on paid leave.

## Formula (`operation_type = 2`)

```text
{employee.base_salary} + {employee.overtime_hours} * {employee.overtime_rate} - {employee.deduction}
({a} * {b}) / |10|
```

| Token | Meaning |
|---|---|
| `{attr}` | current numeric value inside the window; missing → `0` |
| `\|n\|` | numeric constant, e.g. `\|10\|`, `\|0.25\|` |
| `+ - * / ( )` | operators with normal precedence |

Any other character raises an error. Division by zero yields `0`.

## Case (`operation_type = 3`)

```text
(cond, cond, ...)=>number || (cond, ...)=>number || ...
```

| Condition | Meaning |
|---|---|
| `{attr}=value` | text equality |
| `{attr}$a-b` | numeric range, `a <= value <= b` (non-negative bounds) |

- Conditions in a block are ANDed.
- Blocks are tried left to right; the first match returns its number.
- No match → `NULL` → the member is left out of the group sum.

Demo (family and seniority allowance):

```text
({employee.has_children}=yes,{employee.years_of_service}$5-50)=>500
|| ({employee.has_children}=yes)=>300
|| ({employee.years_of_service}$10-50)=>200
```

## Min/Max (`operation_type = 4`)

```text
min({employee.overtime_hours},|40|)
max({a},{b})
```

- Arguments are attributes or `|n|` constants.
- A missing attribute counts as `0` (so `min` with a missing value returns `0`).

Demo: `min({employee.overtime_hours},|40|)` caps payable overtime at 40 hours per employee.

## Output

| Type | Per member | Per group |
|---|---|---|
| 1 | `1` | `COUNT(DISTINCT member)` |
| 2, 3, 4 | evaluator result | `GREATEST(SUM(result), 0)` |

The result is written as `value = [number]` with `member_rand_id = group value`.
