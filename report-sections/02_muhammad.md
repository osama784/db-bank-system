# القسم الثاني — البيانات التجريبية، الأمان، السجلات، النسخ الاحتياطي، وتحليل فهارس Bitmap (محمد)

> **الخطوة 2 — بوابة G2 (مسودة جاهزة بانتظار التقاط المخرجات الفعلية من حاوية Oracle).**
> المهام المغطّاة: **Seed Data، A7، A8، A9، B8**.
> الملفات: `sql/02_muhammad/03_seed_data.sql`، `04_role_and_grants.sql`، `04_role_tests.sql`، `05_redo_log.sql`، `06_backup_precheck.sql`، `06_datapump_export.cmd`، `06_rman_backup.rman`، `07_bitmap_demo.sql`، `render_outputs.py`.
> المخرجات المتوقعة (تُلتقط عند التشغيل الفعلي على `oracle-bank`): `outputs/02_muhammad/seed_verification.txt`، `A7_role_grants_setup.txt`، `A7_role_positive_tests.txt`، `A7_role_negative_tests.txt`، `A8_redo_before_after.txt`، `A9_log_mode.txt`، `A9_segments_by_tablespace.txt`، `A9_datapump_export.log`، `A9_rman_backup.log`، `B8_cardinalities.txt`، `B8_bitmap_demo_plan.txt`.
>
> **ملاحظة:** لم تُختلق أي مخرجات؛ كل النتائج الفعلية يجب التقاطها من تشغيل حقيقي على حاوية `oracle-bank` قبل إغلاق بوابة **G2**.

---

## 1. البيانات التجريبية (`03_seed_data.sql`)

**السؤال الأصلي (من ملاحظات الوظيفة):**
> يجب ملء الجداول ببيانات تجريبية للتحقق وتجريب الأكواد.

**المطلوب:** تعبئة الجداول العشرة ببيانات تجريبية متماسكة وفق عقد `§6.6` وبما يحقق قاعدة المدرّسة **D15** (كل عميل يملك حساباً واحداً على الأقل)، لتكون قاعدة الاختبار المرجعية لباقي الفريق (B1، B7، B10، B11).

**الشرح:**
- تُدرج السجلات بمعرّفات صريحة أقل من `1000` (مثل الحسابات `101–111` والعملاء `1–6` والقروض `1–5`) لكي لا تتصادم مع القيم التلقائية لأعمدة `IDENTITY` التي تبدأ من `1000` (القرار **D7**).
- يبدأ السكربت بحذف آمن حسب ترتيب المفاتيح الأجنبية (من الأبناء إلى الآباء) حتى يكون قابلاً لإعادة التشغيل (`re-runnable`). كما يتحقق من وجود `AUDIT_LOG` لتنظيفه عند إعادة التحميل، لكن يُنصح دائماً بتنفيذ التعبئة قبل تثبيت قوادح المتابعة (**D11**).
- يراعي ترتيب الإدراج الاعتماديات: `BRANCH` ← `EMPLOYEE` ← `CUSTOMER` ← `EXTERNAL_CUSTOMER` ← `ACCOUNT` ← `CUSTOMER_ACCOUNT` ← `CARD` ← `LOAN` ← `LOAN_PAYMENT` ← `TRANSACTION`.
- جميع النصوص باللغة الإنجليزية ASCII والتواريخ بصيغة ANSI القياسية (`DATE 'YYYY-MM-DD'` و`TIMESTAMP 'YYYY-MM-DD HH24:MI:SS'`) لتفادي مشاكل `NLS_DATE_FORMAT` (**D9**).
- **أعداد السجلات حسب العقد:**

| الجدول | العدد | ملاحظات |
|---|---|---|
| `BRANCH` | 3 | الفروع `1–3` (`BR-001` إلى `BR-003`) |
| `EMPLOYEE` | 5 | 3 في الفرع 1، و1 في كل من الفرعين 2 و3 |
| `CUSTOMER` | 6 | العملاء `1–6` (جميعهم يملكون حساباً على الأقل — **D15**) |
| `EXTERNAL_CUSTOMER` | 3 | عملاء بنوك خارجية مع `IBAN` بطول 24 خانة |
| `ACCOUNT` | 11 | `101–111`، مجموع الأرصدة `108,200.00` (`101 = 25,000.00`, `102 = 8,000.00`, `111 = 5,000.00`) |
| `CUSTOMER_ACCOUNT` | 13 | حسابان مشتركان: `103` (`0.50 + 0.50`) و`108` (`0.60 + 0.40`)؛ مجموع نسب كل حساب = `1.00` |
| `CARD` | 6 | 4 بطاقات `ACTIVE` (تنتهي في 2029–2030)، 1 `BLOCKED`، 1 `EXPIRED` (2023) |
| `LOAN` | 5 | 4 قروض `APPROVED` وقرض واحد `PENDING` (رقم 5 بلا دفعات) |
| `LOAN_PAYMENT` | 12 | سلسلة `Remaining_Balance` مطابقة لـ **D2** وحالات `Payment_Status` مطابقة لـ **D4** |
| `TRANSACTION` | 15 | مزيج `DEPOSIT`/`WITHDRAWAL`/`TRANSFER` + بطاقات (1، 2، 3، 6) + عملاء خارجيون (1، 3) + عمليات موظفين وصراف آلي (ATM) + إيداع `15,000.00` في الحساب `105` |

- ينتهي السكربت بـ `COMMIT;` وتحديث إحصائيات المحسّن عبر `DBMS_STATS.GATHER_SCHEMA_STATS(ownname => 'HOMEWORKU')`، ثم كتلة تحقق تطبع: أعداد الصفوف، مجموع نسب الملكية لكل حساب، **العملاء بلا حساب (يجب أن يعيد 0 صف)**، أرصدة الحسابات المرجعية، صافي أرصدة العملاء (مرجع **B1**)، ملخص المتأخرات (مرجع **B10**)، وأكبر `ID` في كل جدول (`< 1000`).

**القيم المرجعية المحسوبة من بيانات العقد (تم التحقق منها برمجياً خارج Oracle):**
- **مرجع B1 (صافي الرصيد = مجموع الأرصدة الموزونة − إجمالي المتبقي من القروض المعتمدة):**
  - C1 (Ahmed Khalil): `23,000.00`
  - C2 (Sara Haddad): `-2,600.00`
  - C3 (Omar Nasser): `23,500.00`
  - C4 (Lina Mansour): `17,700.00`
  - C5 (Khalid Amin): `7,600.00` (القرض 5 بحالة `PENDING` مستثنى)
  - C6 (Rana Youssef): `5,000.00` (الحساب `111` — قاعدة **D15**)
  - الإجمالي: `108,200.00 - 34,000.00 = 74,200.00`.
- **مرجع B10 (تقرير القروض المتأخرة حيث `Late_Fee > 0`):**
  1. العميل `2` (Sara Haddad) — القرض `3` (`20,000.00`) — `3` دفعات — غرامات `165.00` — آخر دفعة `2025-07-10`.
  2. العميل `3` (Omar Nasser) — القرض `4` (`9,000.00`) — `2` دفعتان — غرامات `50.00` — آخر دفعة `2025-11-20`.
  3. العميل `1` (Ahmed Khalil) — القرض `1` (`12,000.00`) — `1` دفعة — غرامة `25.00` — آخر دفعة `2025-05-15`.

**الكود:** الملف الكامل في `sql/02_muhammad/03_seed_data.sql`.

**المخرجات:** `outputs/02_muhammad/seed_verification.txt` *(بانتظار الالتقاط من التشغيل الفعلي على `oracle-bank`)*.

---

## A7 — إنشاء دور وصلاحيات واختبارات إثبات الصلاحيات

**السؤال الأصلي:**
> إنشاء دور ومنحه صلاحيات الاتصال بقاعدة البيانات وإنشاء فهارس بالإضافة إلى صلاحية قراءة وDML لجدول معين من حساب آخر واسناده لحساب homeworku، كتابة استعلامات اختبارية لإثبات صحة الصلاحيات الممنوحة لحساب homeworku.

**المطلوب:** إنشاء المخطط المساعد `HOMEWORK_OTHER` والدور `HOMEWORK_ROLE` ومنح أقل صلاحية لازمة (`Least Privilege`)، ثم إثبات ذلك باختبارات إيجابية وسلبية.

**الشرح:**
- أُنشئ المستخدم المساعد `HOMEWORK_OTHER` (كلمة المرور `Homework2026`) ضمن مساحة التخزين الافتراضية **`USERS`** (حصة `10M`) **وليس** `HOMEWORKTS`، وذلك لإبقاء `HOMEWORKTS` خاصاً بمقاطع `HOMEWORKU` فقط من أجل النسخ الاحتياطي الفيزيائي بـ RMAN في المهمة **A9**.
- أُنشئ جدولان داخل `HOMEWORK_OTHER`:
  1. `BRANCH_TARGETS` (3 صفوف): الجدول الوحيد المسموح بقراءته والتعديل عليه (DML) عبر الدور.
  2. `SECRET_TABLE` (صفان): غير ممنوح للدور، يُستخدم لإثبات المنع.
- أُنشئ الدور `HOMEWORK_ROLE` ومُنح:
  - `CREATE SESSION`, `CREATE INDEX`
  - `SELECT, INSERT, UPDATE, DELETE` على `homework_other.branch_targets`
  ثم أُسند إلى `HOMEWORKU`.
- مُنحت صلاحية `EXECUTE ON SYS.DBMS_LOCK` مباشرة إلى `HOMEWORKU` (مطلب مساعد لمحاكاة التأخير بين جلستين في المهمة **B11**، إذ لا تعمل صلاحية `DBMS_LOCK` داخل إجراءات definer-rights إذا مُنحت عبر دور فقط).
- **ملاحظة من الخطوة السابقة (G1):** يملك `HOMEWORKU` فعلياً **3** صلاحيات نظام مباشرة في `DBA_SYS_PRIVS` هي `CREATE SESSION`, `CREATE TABLE`, `CREATE SEQUENCE` (الأخيرة ضرورية في أوراكل لإنشاء أعمدة `IDENTITY`).

**حالات الاختبار في `04_role_tests.sql`:**
- **إيجابية (`A7_role_positive_tests.txt`):**
  1. `SELECT role FROM session_roles` يُظهر `HOMEWORK_ROLE`.
  2. `SELECT / INSERT / UPDATE / DELETE` على `homework_other.branch_targets` تنجح مع إعادة الجدول إلى 3 صفوف.
  3. `CREATE INDEX ix_role_proof ON account (Account_Type)` ينجح على جدول يملكه `HOMEWORKU`، ثم يُحذف الفهرس.
  4. استدعاء `SYS.DBMS_LOCK.SLEEP(0.1)` ينجح.
- **سلبية (`A7_role_negative_tests.txt`):**
  4. `SELECT * FROM homework_other.secret_table` → `ORA-00942`.
  5. `ALTER TABLE homework_other.branch_targets ADD (x NUMBER)` → `ORA-01031` (الدور يعطي DML لا DDL).
  6. `CREATE INDEX ix_bad ON homework_other.branch_targets (Branch_ID)` → `ORA-01031` (فهرسة جدول مملوك لمستخدم آخر تتطلب `CREATE ANY INDEX`).
  7. `SET ROLE NONE` ثم `SELECT * FROM homework_other.branch_targets` → `ORA-00942` (دليل أن الصلاحية تأتي عبر الدور لا مباشرة)، ثم `SET ROLE HOMEWORK_ROLE` فيعود الوصول بنجاح.

**الكود:**
- `sql/02_muhammad/04_role_and_grants.sql` (يُنفّذ بصلاحية `SYSDBA` على `FREEPDB1`).
- `sql/02_muhammad/04_role_tests.sql` (يُنفّذ بحساب `homeworku`).

**المخرجات:** `A7_role_grants_setup.txt`، `A7_role_positive_tests.txt`، `A7_role_negative_tests.txt` *(بانتظار الالتقاط الفعلي)*.

---

## A8 — إجبار Oracle على الانتقال إلى ملف Redo Log التالي

**السؤال الأصلي:**
> كيف يمكننا إجبار Oracle على الانتقال من ملف Redo Log الحالي إلى الملف التالي، اكتب استعلام يظهر حالة الملفات، طباعة الخرج.

**الشرح:**
- يتم إجبار أوراكل على إغلاق مجموعة الـ Redo Log الحالية والانتقال إلى المجموعة التالية عبر الأمر:
  ```sql
  ALTER SYSTEM SWITCH LOGFILE;
  ```
- يسبق ذلك اختيارياً `ALTER SYSTEM CHECKPOINT;` لإغلاق الكتابات وتحديث ترويسة ملفات البيانات بشكل نظيف، وفي وضع `ARCHIVELOG` يقوم المعالج `ARCn` بأرشفة الملف الممتلئ قبل عودته إلى الحالة `INACTIVE`.
- يعرض السكربت حالة الملفات عبر `V$LOGFILE` و`V$LOG` قبل التبديل وبعده للتحقق من انتقال الحالة `CURRENT` إلى المجموعة التالية وزيادة `SEQUENCE#` بمقدار 1.
- **ملاحظة خاصة بإصدارات 12c+/23ai:** قد يظل العمود `V$LOG.ARCHIVED` يعرض `NO` في بعض الحالات التوافقية، لذا يتضمن السكربت أيضاً الاستعلام من `V$ARCHIVED_LOG` و`V$LOG_HISTORY` لإثبات الأرشفة الفعلية.

**الكود:** `sql/02_muhammad/05_redo_log.sql` (يُنفّذ بصلاحية `SYSDBA`).

**المخرجات:** `outputs/02_muhammad/A8_redo_before_after.txt` *(بانتظار الالتقاط الفعلي)*.

---

## A9 — النسخ الاحتياطي لكامل عناصر الحساب `homeworku` مع `log`

**السؤال الأصلي:**
> اكتب التعليمات المناسبة لأخذ نسخة احتياطية لكامل عناصر الحساب homeworku وإضافة log للعملية.

**معلومة محورية (من المهم توضيحها في المقابلة):**
أداة **RMAN** هي أداة نسخ احتياطي **فيزيائية** ولا تدعم نسخ مخطط مستخدم واحد مباشرة (لا يوجد أمر `BACKUP SCHEMA` في RMAN). لذلك يتكامل الحل من جزأين:

1. **الجزء الأول — النسخ المنطقي الكامل للحساب عبر Data Pump (`expdp`)** *(الإجابة المباشرة عن «كامل عناصر الحساب + log»)*:
   - ينشئ `06_backup_precheck.sql` كائن الدليل `HOMEWORK_BACKUP_DIR` مشيراً إلى `/opt/oracle/backup/homeworku` داخل الحاوية ويمنح `READ, WRITE` لـ `HOMEWORKU`، كما يتأكد من `ARCHIVELOG` ومن وجود جميع مقاطع `HOMEWORKU` حصراً داخل `HOMEWORKTS` (وأن `HOMEWORK_OTHER` داخل `USERS`).
   - ينفّذ `06_datapump_export.cmd` الأمر:
     ```bat
     expdp homeworku/Homework2026@//localhost:1521/FREEPDB1 ^
       SCHEMAS=HOMEWORKU DIRECTORY=HOMEWORK_BACKUP_DIR ^
       DUMPFILE=homeworku_%U.dmp LOGFILE=A9_datapump_export.log REUSE_DUMPFILES=YES
     ```
   - يُسجِّل الملف `A9_datapump_export.log` كافة أنواع الكائنات المُصدَّرة وعددها وتأكيد الاكتمال. وتبقى ملفات `.dmp` خارج مستودع Git.

2. **الجزء الثاني — النسخ الفيزيائي المكمّل عبر RMAN**:
   - ينفّذ `06_rman_backup.rman` (متصلاً بالـ PDB `FREEPDB1` وليس جذر CDB):
     ```text
     CONFIGURE CONTROLFILE AUTOBACKUP ON;
     BACKUP AS COMPRESSED BACKUPSET TABLESPACE HOMEWORKTS;
     LIST BACKUP OF TABLESPACE HOMEWORKTS SUMMARY;
     REPORT SCHEMA;
     ```
   - **تنبيه تقني:** شيفرات PL/SQL وتعريفات الـ Views تُخزَّن في قاموس البيانات (`SYSTEM`/`SYSAUX`) لا في `HOMEWORKTS`، ولذلك فإن **Data Pump** هو النسخة المنطقية الكاملة لكائنات الحساب، بينما يكمله **RMAN** على المستوى الفيزيائي (وفي بيئة الإنتاج الكاملة يُستخدم `BACKUP DATABASE PLUS ARCHIVELOG;`).
   - يُعاد تشغيل النسختين الاحتياطيتين في مرحلة التكامل النهائي (**G6**) لتشمل كائنات علاء وياسين وأمجد أيضاً.
   - **ملاحظة CDB/PDB:** إن أعاد `CONFIGURE CONTROLFILE AUTOBACKUP ON;` خطأً عند الاتصال بـ PDB مباشرة، يُنفّذ هذا السطر مرة واحدة متصلاً بجذر CDB (`rman target /`).

**الكود:**
- `sql/02_muhammad/06_backup_precheck.sql` (`SYSDBA` على `FREEPDB1`)
- `sql/02_muhammad/06_datapump_export.cmd` (`expdp` مع `LOGFILE`)
- `sql/02_muhammad/06_rman_backup.rman` (`RMAN` مع `log=...`)

**المخرجات:** `A9_log_mode.txt`، `A9_segments_by_tablespace.txt`، `A9_datapump_export.log`، `A9_rman_backup.log` *(بانتظار الالتقاط الفعلي)*.

---

## B8 — تحليل الجداول والحقول المناسبة لـ Bitmap Indexes

**السؤال الأصلي:**
> حدد الجداول والحقول الممكن بناء Indexes Bitmap عليها مع توضيح الأسباب.

### ما هو Bitmap Index؟
فهرس Bitmap يخزن **مصفوفة بتّات (Bitmap)** لكل قيمة مميّزة في العمود (بت لكل صف: `1` إن طابق القيمة، `0` إن لم يطابقها)، بخلاف فهرس **B-tree** الذي يخزن شجرة متوازنة تربط كل قيمة بمؤشرات `ROWID`. يتفوق Bitmap عند توافر شرطين:
1. **تعدّدية منخفضة (Low Cardinality):** عدد صغير جداً من القيم المميزة مقارنةً بعدد الصفوف.
2. **عبء عمل للقراءة أساساً (Read-Mostly / OLAP):** مثل مستودعات البيانات والتقارير التحليلية.

### الأعمدة المرشحة (مقابل قيم العقد التجريبي)

| الجدول.العمود | القيم المسموحة (Domain) | القيم الفعلية في الـ Seed | عدد الصفوف | سبب ملاءمته لـ Bitmap |
|---|---|---|---|---|
| `TRANSACTION.TRANSACTION_TYPE` | 3 (`DEPOSIT`, `TRANSFER`, `WITHDRAWAL`) | 3 | 15 | تجميع وتقارير حسب نوع الحركة ودمج `AND`/`OR` قبل قراءة الصفوف |
| `CARD.CARD_TYPE` | 3 (`DEBIT`, `CREDIT`, `PREPAID`) | 3 | 6 | استعلامات إحصائية حسب نوع البطاقة |
| `CARD.CARD_STATUS` | 4 (`ACTIVE`, `BLOCKED`, `EXPIRED`, `INACTIVE`) | 3 | 6 | فرز سريع لبطاقات نشطة/محظورة/منتهية و`COUNT(*)` |
| `LOAN.APPROVAL_STATUS` | 3 (`PENDING`, `APPROVED`, `REJECTED`) | 2 | 5 | تقارير حالة الموافقة على القروض |
| `ACCOUNT.ACCOUNT_TYPE` | 3 (`CHECKING`, `SAVINGS`, `BUSINESS`) | 3 | 11 | تقارير تصنيف الحسابات حسب النوع |
| `LOAN_PAYMENT.PAYMENT_STATUS` | 3 (`PAID`, `PARTIAL`, `OVERDUE`) | 2 | 12 | تقارير متابعة السداد والمتأخرات (أو عمود مشتق لـ `Late_Fee > 0`) |
| `EMPLOYEE.POSITION` | قليلة (حسب المسميات الوظيفية) | 3 | 5 | استعلامات الموارد البشرية والفروع |

### الأعمدة غير المناسبة (ولماذا)
- **المعرّفات والأعمدة الفريدة/عالية التعددية (High Cardinality):** مثل `ACCOUNT.Account_Number` (11/11)، `CARD.Card_Number` (6/6)، `CUSTOMER.Email` (6/6)، `EXTERNAL_CUSTOMER.IBAN_Number` (3/3)، ومفاتيح PK/FK مثل `Customer_ID`, `Account_ID`, `Loan_ID` — هذه تُنشأ عليها فهارس **B-tree** لأن Bitmap يتضخم ويفقد جدواه.

### تحذير حاسم حول بيئة OLTP
**لا يُنصح بترك فهارس Bitmap على جداول هذا النظام الفعلية** (`TRANSACTION`, `ACCOUNT`, `LOAN_PAYMENT`) لأنها بيئة معاملات متزامنة (**OLTP**):
- تعديل صف واحد في جدول عليه Bitmap Index يؤدي إلى **قفل مقطع الـ Bitmap كاملاً** لتلك القيمة، ما يحجب الإدخالات والتعديلات المتزامنة الأخرى على صفوف مختلفة تشترك بالقيمة نفسها (مثلاً عمليتا `DEPOSIT` متزامنتان).
- كلفة صيانة الـ Bitmap عند التعديلات المتكررة صفّاً بصفّ مرتفعة.
- لذلك يُناسب Bitmap نسخة تقارير منفصلة / مستودع بيانات (**Data Warehouse / Read-Only Copy**)، بينما تبقى فهارس **B-tree** هي الخيار الصحيح للنظام التشغيلي.

### العرض التجريبي (`sql/02_muhammad/07_bitmap_demo.sql`)
- يعرض `COUNT(*)` و`COUNT(DISTINCT ...)` للأعمدة المرشحة وغير المرشحة (`B8_cardinalities.txt`).
- ينشئ فهرساً تجريبياً مؤقتاً `BIX_TXN_TYPE_DEMO` على `TRANSACTION (TRANSACTION_TYPE)`، ويطبع خطة التنفيذ الافتراضية ثم خطة التنفيذ بالتلميح `/*+ INDEX(transaction BIX_TXN_TYPE_DEMO) */` لإظهار مسار الوصول (`BITMAP CONVERSION` / `BITMAP INDEX SINGLE VALUE`) لأن المحسّن قد يفضّل `FULL TABLE SCAN` على 15 صفاً فقط (`B8_bitmap_demo_plan.txt`).
- **يحذف الفهرس التجريبي في نهاية السكربت** ويتحقق من عدم بقائه على جدول OLTP.

**المخرجات:** `B8_cardinalities.txt`، `B8_bitmap_demo_plan.txt` *(بانتظار الالتقاط الفعلي)*.
