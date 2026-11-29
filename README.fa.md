<div dir="rtl">

# EAV Rule Engine

**قوانین کسب‌وکار به‌شکل داده، اجرا درون PostgreSQL، روی مدل Entity-Attribute-Value.**

[English](README.md) · [معماری](docs/architecture.fa.md) · [مرجع DSL](docs/dsl-reference.md)

---

مدل EAV اسکیمای منعطف می‌دهد: اضافه‌کردن یک ویژگی جدید نیازی به migration ندارد. ولی راهی برای *محاسبه* روی همین داده‌ها نمی‌دهد. هر عدد جدید («تعداد پرسنل فعال هر واحد»، «حقوق خالص هر مرکز هزینه»، «کمک‌هزینه بر اساس وضعیت خانوادگی و سابقه») معمولاً یعنی کد جدید در بک‌اند و یک deploy دیگر.

این پروژه یک موتور قوانین کوچک کنار جدول EAV اضافه می‌کند. هر قانون یک سطر در جدول است و مشخص می‌کند کدام اعضا انتخاب شوند، برای هر عضو چه مقداری حساب شود، بر اساس چه چیزی گروه‌بندی شوند و نتیجه کجا نوشته شود. نتیجه دوباره در همان جدول EAV ذخیره می‌شود؛ پس خروجی یک قانون می‌تواند ورودی قانون بعدی باشد.

</div>

```text
 rules table ──► orchestrator ──► filter ──► per-member evaluator ──► group & aggregate ──► base.eav
                     ▲                                                                        │
                     └────────────────────── output becomes input ────────────────────────────┘
```

<div dir="rtl">

## قابلیت‌ها

| عملیات | خروجی برای هر گروه | نمونه فرمول |
|---|---|---|
| `1` شمارش | تعداد اعضای متمایزِ منطبق با فیلتر | – |
| `2` فرمول | جمع یک عبارت ریاضی | `{base_salary} + {overtime_hours} * {overtime_rate} - {deduction}` |
| `3` شرطی | جمع مقدار اولین بلوک شرطیِ منطبق | `({has_children}=yes,{years_of_service}$5-50)=>500 \|\| ({years_of_service}$10-50)=>200` |
| `4` کمینه/بیشینه | جمع min یا max هر عضو | `min({overtime_hours},\|40\|)` |

- **DSL فیلتر** برای انتخاب اعضا: `{status}:active | {status}:paid_leave`
- **خواندن زمان‌مند**: هر محاسبه روی یک بازهٔ زمانی انجام می‌شود (مثلاً یک ماه حقوق)
- **override دستی**: رکوردی با `fix = 1` هنگام خواندن مقدار، اولویت دارد
- **اجرای کامل یا افزایشی**: همه گروه‌ها، یا فقط یک گروه و چند قانون مشخص
- **فقط SQL**: توابع PL/pgSQL، بدون extension، روی PostgreSQL 16 به بالا

## اجرای سریع

پیش‌نیاز: Docker همراه با Compose.

</div>

```bash
git clone https://github.com/mohammadreza18m/Rule-engine.git
cd Rule-engine

./scripts/run-demo.sh            # Linux / macOS
.\scripts\run-demo.ps1           # Windows PowerShell
```

<div dir="rtl">

اسکریپت، PostgreSQL را روی پورت `5433` بالا می‌آورد، اسکیما، دادهٔ ساختگی حقوق ماه ژانویهٔ 2026، موتور و پنج قانون نمونه را بارگذاری می‌کند و موتور را اجرا می‌کند:

</div>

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

<div dir="rtl">

با `--reset` یا `-Reset` دیتابیس از نو ساخته می‌شود. اتصال با هر کلاینتی: `postgres://rule_engine:rule_engine@localhost:5433/rule_engine`

## نحوهٔ استفاده

</div>

```sql
-- همه قوانین فعال، همه گروه‌ها، ماه حقوق ژانویهٔ 2026
SELECT * FROM var.fn_run_aggregation_rules(
    '2026-01-01T00:00:00Z', '2026-01-31T23:59:59Z');

-- فقط یک واحد و قوانین مشخص (به‌روزرسانی افزایشی)
SELECT * FROM var.fn_run_aggregation_rules(
    '2026-01-01T00:00:00Z', '2026-01-31T23:59:59Z',
    p_group_value  => 'dept.engineering',
    p_rule_row_ids => ARRAY[2]);
```

<div dir="rtl">

اضافه‌کردن یک قانون فقط یک `INSERT` است:

</div>

```sql
INSERT INTO var.eav_aggregation_rules
    (title, operation_type, group_attribute_rand_id, filter_composition, formula,
     target_entity_rand_id, target_attribute_rand_id, ord)
VALUES
    ('Net payroll per department', 2, 'employee.department', '{employee.status}:active',
     '{employee.base_salary} + {employee.overtime_hours} * {employee.overtime_rate} - {employee.deduction}',
     'entity.department', 'department.net_payroll', 20);
```

<div dir="rtl">

## ساختار ریپو

</div>

```text
src/sql/        توابع موتور (محصول اصلی)
demo/           اسکیما، دادهٔ ساختگی حقوق، قوانین نمونه، اسکریپت دمو
scripts/        run-demo.sh / run-demo.ps1
docs/           معماری، مرجع DSL (EN / FA)
```

<div dir="rtl">

## محدودیت‌های شناخته‌شده

موتور عمداً کوچک نگه داشته شده است. قبل از استفاده روی دادهٔ حجیم، بخش محدودیت‌ها در [مستند معماری](docs/architecture.fa.md) را بخوانید: ارزیابی سطر به سطر، قاعدهٔ «شروع داخل بازه» برای زمان، نبودِ ترتیب‌دهی خودکار وابستگی بین قوانین، و یک DSL حداقلی.

## پیشینه

برگرفته و عمومی‌شده از موتوری که در یک سیستم عملیاتی استفاده می‌شود. همهٔ نام‌ها و داده‌های این ریپو ساختگی‌اند.

## نویسندگان

- محمدرضا عبداله‌پور
- عرفان کیانی
- علی عدیلی‌پور

## مجوز

[MIT](LICENSE)

</div>
