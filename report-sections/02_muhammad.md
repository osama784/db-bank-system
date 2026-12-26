# القسم الثاني — البيانات التجريبية، الأمان، السجلات، النسخ الاحتياطي، وتحليل فهارس Bitmap (محمد)

> **الخطوة 2 — بوابة G2 (تم التنفيذ الفعلي على Oracle Database 23ai Free — Release 23.0.0.0.0).**
> المهام المغطّاة: **Seed Data، A7، A8، A9، B8**.
> الملفات: `sql/02_muhammad/03_seed_data.sql`، `04_role_and_grants.sql`، `04_role_tests.sql`، `05_redo_log.sql`، `06_backup_precheck.sql`، `06_datapump_export.cmd`، `06_rman_backup.rman`، `07_bitmap_demo.sql`، `render_outputs.py`.
> المخرجات الفعلية المُلتقطة (`outputs/02_muhammad/` — ملف نصي + صورة `.png` لكل ملف): `seed_verification.txt`، `A7_role_grants_setup.txt`، `A7_role_positive_tests.txt`، `A7_role_negative_tests.txt`، `A8_redo_before_after.txt`، `A9_log_mode.txt`، `A9_segments_by_tablespace.txt`، `A9_datapump_export.log`، `B8_cardinalities.txt`، `B8_bitmap_demo_plan.txt`.
>
> **ملاحظة حول RMAN (A9):** سكربت `06_rman_backup.rman` جاهز وموثق، لكن الصورة `gvenzl/oracle-free:23.9-slim` تحذف الملف التنفيذي `rman` من `$ORACLE_HOME/bin` لتقليل الحجم، لذا يلزم تشغيله على الصورة الكاملة `gvenzl/oracle-free:23.9` أو تثبيت Oracle محلي كامل عند التكامل النهائي (**G6**).

---

## 1. البيانات التجريبية (`03_seed_data.sql`)

**السؤال الأصلي (من ملاحظات الوظيفة):**
> يجب ملء الجداول ببيانات تجريبية للتحقق وتجريب الأكواد.

**المطلوب:** تعبئة الجداول العشرة ببيانات تجريبية متماسكة وفق عقد `§6.6` وبما يحقق قاعدة المدرّسة **D15** (كل عميل يملك حساباً واحداً على الأقل)، لتكون قاعدة الاختبار المرجعية لباقي الفريق (B1، B7، B10، B11).

**الشرح:**
- تُدرج السجلات بمعرّفات صريحة أقل من `1000` (الحسابات `101–111`، العملاء `1–6`، القروض `1–5`) لكي لا تتصادم مع القيم التلقائية لأعمدة `IDENTITY` التي تبدأ من `1000` (القرار **D7**).
- يبدأ السكربت بحذف آمن حسب ترتيب المفاتيح الأجنبية (من الأبناء إلى الآباء) حتى يكون قابلاً لإعادة التشغيل (`re-runnable`).
- جميع النصوص باللغة الإنجليزية ASCII والتواريخ بصيغة ANSI القياسية (`DATE 'YYYY-MM-DD'` و`TIMESTAMP 'YYYY-MM-DD HH24:MI:SS'`) لتفادي مشاكل `NLS_DATE_FORMAT` (**D9**).
- ينتهي السكربت بـ `COMMIT;` وتحديث إحصائيات المحسّن عبر `DBMS_STATS.GATHER_SCHEMA_STATS(ownname => 'HOMEWORKU')`، ثم كتلة تحقق شاملة.

**ملخص الأعداد المحقّقة فعلياً (`outputs/02_muhammad/seed_verification.txt`):**

| الجدول | العدد الفعلي | أكبر ID | ملاحظات |
|---|---|---|---|
| `BRANCH` | 3 | 3 | الفروع `BR-001` إلى `BR-003` |
| `EMPLOYEE` | 5 | 5 | 3 في الفرع 1، و1 في الفرعين 2 و3 |
| `CUSTOMER` | 6 | 6 | جميعهم يملكون حساباً على الأقل (**D15**: `no rows selected`) |
| `EXTERNAL_CUSTOMER` | 3 | 3 | عملاء خارجيون مع `IBAN` |
| `ACCOUNT` | 11 | 111 | مجموع الأرصدة **`108,200`** (`101=25000`, `102=8000`, `111=5000`) |
| `CUSTOMER_ACCOUNT` | 13 | — | مجموع نسب الملكية لكل حساب = `1.00` (المشتركان `103`, `108`) |
| `CARD` | 6 | 6 | 4 `ACTIVE` (2029–2030)، 1 `BLOCKED`، 1 `EXPIRED` |
| `LOAN` | 5 | 5 | 4 `APPROVED`، 1 `PENDING` (رقم 5 بلا دفعات) |
| `LOAN_PAYMENT` | 12 | 12 | متوافقة مع **D2** و**D4** |
| `TRANSACTION` | 15 | 15 | تشمل بطاقات (1، 2، 3، 6)، خارجي صادر/وارد، موظفين/ATM، وإيداع `15,000` في `105` |

**النتائج المرجعية الفعلية من Oracle 23ai:**
- **مرجع B1:** `C1=23000`، `C2=-2600`، `C3=23500`، `C4=17700`، `C5=7600`، `C6=5000` (الأصول `108,200` − الدين المعتمد `34,000` = `74,200`).
- **مرجع B10 (بالترتيب الفعلي):**
  1. العميل `2` (`Sara Haddad`) — القرض `3` (`20000`) — `3` دفعات — غرامات `165` — آخر دفعة `2025-07-10`.
  2. العميل `3` (`Omar Nasser`) — القرض `4` (`9000`) — دفعتان — غرامات `50` — آخر دفعة `2025-11-20`.
  3. العميل `1` (`Ahmed Khalil`) — القرض `1` (`12000`) — `1` دفعة — غرامة `25` — آخر دفعة `2025-05-15`.

**الكود:** `sql/02_muhammad/03_seed_data.sql`.
**المخرجات:** `outputs/02_muhammad/seed_verification.txt` / `.png`.

---

## A7 — إنشاء دور وصلاحيات واختبارات إثبات الصلاحيات

**السؤال الأصلي:**
> إنشاء دور ومنحه صلاحيات الاتصال بقاعدة البيانات وإنشاء فهارس بالإضافة إلى صلاحية قراءة وDML لجدول معين من حساب آخر واسناده لحساب homeworku، كتابة استعلامات اختبارية لإثبات صحة الصلاحيات الممنوحة لحساب homeworku.

**الشرح وملاحظات التنفيذ الفعلي على Oracle 23ai:**
- أُنشئ المستخدم المساعد `HOMEWORK_OTHER` ضمن مساحة التخزين **`USERS`** (حصة `10M`) وليس `HOMEWORKTS` (4 مقاطع في `USERS` مقابل 0 مقطع خارج `HOMEWORKTS` لـ `HOMEWORKU`).
- أُنشئ جدولان داخل `HOMEWORK_OTHER`: `BRANCH_TARGETS` (3 صفوف — ممنوح للدور) و`SECRET_TABLE` (صفان — غير ممنوح).
- أُنشئ الدور `HOMEWORK_ROLE` ومُنح `CREATE SESSION` و`SELECT, INSERT, UPDATE, DELETE` على `homework_other.branch_targets`، ثم أُسند إلى `HOMEWORKU` (`DEFAULT_ROLE = YES`).
- **ملاحظة تقنية مهمة على Oracle:** عند تجربة `GRANT CREATE INDEX TO homework_role` أعاد Oracle الخطأ **`ORA-00990: missing or invalid privilege`**، لأن **`CREATE INDEX` ليست صلاحية نظام مستقلة في أوراكل**؛ مالك المخطط يملك تلقائياً حق إنشاء فهارس على جداوله، أما فهرسة جداول مستخدم آخر فتتطلب `CREATE ANY INDEX` (وهي غير ممنوحة التزاماً بمبدأ أقل صلاحية).
- مُنحت صلاحية `EXECUTE ON SYS.DBMS_LOCK` مباشرة إلى `HOMEWORKU` لدعم تجربة الجمود (**B11**).
- يملك `HOMEWORKU` مباشرة 3 صلاحيات نظام (`CREATE SESSION`, `CREATE TABLE`, `CREATE SEQUENCE` — كما وثّق أسامة في **G1**).

**نتائج الاختبارات الفعلية:**
- **إيجابية (`A7_role_positive_tests.txt` / `.png`):**
  1. `session_roles` يعرض `HOMEWORK_ROLE`.
  2. `SELECT / INSERT / UPDATE / DELETE` على `homework_other.branch_targets` نجحت وأُعيد الجدول إلى 3 صفوف.
  3. `CREATE INDEX ix_role_proof ON account (Account_Type)` نجح ثم حُذف الفهرس.
  4. `SYS.DBMS_LOCK.SLEEP(0.1)` نجح.
- **سلبية (`A7_role_negative_tests.txt` / `.png`):**
  4. `SELECT * FROM homework_other.secret_table` → `ORA-00942`.
  5. `ALTER TABLE homework_other.branch_targets ADD (x NUMBER)` → `ORA-01031`.
  6. `CREATE INDEX ix_bad ON homework_other.branch_targets (Branch_ID)` → **`ORA-41900`** (في Oracle 23ai؛ يعادل `ORA-01031` في الإصدارات الأقدم).
  7. `SET ROLE NONE` ثم `SELECT * FROM homework_other.branch_targets` → `ORA-00942`، ثم `SET ROLE HOMEWORK_ROLE` فعاد الوصول (3 صفوف).

**الكود:** `sql/02_muhammad/04_role_and_grants.sql` (`SYSDBA`)، `sql/02_muhammad/04_role_tests.sql` (`homeworku`).
**المخرجات:** `A7_role_grants_setup.txt`، `A7_role_positive_tests.txt`، `A7_role_negative_tests.txt` (+ نسخ `.png`).

---

## A8 — إجبار Oracle على الانتقال إلى ملف Redo Log التالي

**السؤال الأصلي:**
> كيف يمكننا إجبار Oracle على الانتقال من ملف Redo Log الحالي إلى الملف التالي، اكتب استعلام يظهر حالة الملفات، طباعة الخرج.

**الشرح وملاحظات التنفيذ الفعلي على Oracle 23ai:**
- أمر الانتقال هو `ALTER SYSTEM SWITCH LOGFILE;` (مسبوقاً بـ `ALTER SYSTEM CHECKPOINT;`).
- **ملاحظة CDB/PDB مهمة:** في Oracle 23ai متعدد المستأجرين، تنفيذ `ALTER SYSTEM SWITCH LOGFILE;` داخل `FREEPDB1` يرفع الخطأ **`ORA-65040: Operation is not allowed from within a pluggable database`**. لذا يُنفَّذ السكربت متصلاً بجذر **CDB** (`sqlplus -S / as sysdba`).
- **ملاحظة `V$LOG_HISTORY`:** العمود `NEXT_TIME` غير موجود في `V$LOG_HISTORY` (`ORA-00904`)؛ استُبدل بـ `FIRST_CHANGE#` و`NEXT_CHANGE#`.
- **النتيجة الفعلية (`A8_redo_before_after.txt` / `.png`):**
  - **قبل التبديل:** Group 1 (`SEQUENCE# 17`, `INACTIVE`, `YES`)، Group 2 (`SEQUENCE# 18`, `CURRENT`, `NO`).
  - **بعد التبديل:** Group 1 (`SEQUENCE# 19`, **`CURRENT`**, `NO`)، Group 2 (`SEQUENCE# 18`, `ACTIVE`, `NO`).
  - أُثبتت الأرشفة من `V$ARCHIVED_LOG` (التسلسلات `13` إلى `17`).

**الكود:** `sql/02_muhammad/05_redo_log.sql` (`SYSDBA` على جذر CDB).
**المخرجات:** `outputs/02_muhammad/A8_redo_before_after.txt` / `.png`.

---

## A9 — النسخ الاحتياطي لكامل عناصر الحساب `homeworku` مع `log`

**السؤال الأصلي:**
> اكتب التعليمات المناسبة لأخذ نسخة احتياطية لكامل عناصر الحساب homeworku وإضافة log للعملية.

**لماذا نحتاج أداتين (Data Pump + RMAN)؟**
- أداة **RMAN** مخصصة للنسخ **الفيزيائي** ولا تدعم `BACKUP SCHEMA` مباشرة.
- أداة **Data Pump (`expdp`)** هي الإجابة المباشرة عن نسخ «كامل عناصر الحساب» (جداول + بيانات + فهارس + قيود + تعليقات + صلاحيات + كائنات PL/SQL لاحقاً) مع ملف `LOGFILE` مدمج.

**ما تم التحقق منه فعلياً (المخرجات النهائية بعد التكامل الكامل — G6):**
1. **الفحص المسبق (`A9_log_mode.txt`, `A9_segments_by_tablespace.txt`):**
   - `FREE` في وضع **`ARCHIVELOG`** و`FREEPDB1` في وضع **`READ WRITE`**.
   - جميع مقاطع `HOMEWORKU` داخل **`HOMEWORKTS`** فقط بعد تركيب كل وحدات الجزء الثاني: `11` جدولاً (`0.69 MB`، منها `AUDIT_LOG`)، `17` فهرساً (`1.06 MB`)، و`2` `LOBINDEX` (`0.13 MB`) مع `2` `LOBSEGMENT` (`0.5 MB`)، و`SEGMENTS_OUTSIDE_HOMEWORKTS = 0`.
   - مقاطع `HOMEWORK_OTHER` داخل **`USERS`** (`4` مقاطع).
   - أُنشئ الدليل `HOMEWORK_BACKUP_DIR` (`'/opt/oracle/backup/homeworku'`) ومنح `READ, WRITE` لـ `HOMEWORKU`.
2. **التصدير المنطقي Data Pump (`A9_datapump_export.log`):**
   - **اكتشاف تشغيلي مهم جداً:** عند تشغيل `expdp` بحساب `HOMEWORKU` مباشرة فشل بالخطأ **`ORA-02391: exceeded simultaneous SESSIONS_PER_USER limit`** في العامل `DW00`، لأن الـ Profile **`HOMEWORKPF`** (من المهمة **A5**) يقيد `HOMEWORKU` بجلستين متزامنتين فقط بينما Data Pump يفتح **3 جلسات** (العميل + `DM00` + `DW00`).
   - **الحل الصحيح دون إضعاف `HOMEWORKPF`:** تنفيذ `expdp` بحساب **`SYSTEM`** مع `SCHEMAS=HOMEWORKU`؛ وقد اكتمل التصدير النهائي بنجاح تام:
     - `Job "SYSTEM"."SYS_EXPORT_SCHEMA_01" successfully completed at Sat Dec 26 19:42:50 2026 elapsed 0 00:00:44` (ملف التفريغ `/opt/oracle/backup/homeworku/homeworku_01.dmp` بحجم `1,183,744` بايت ≈ `1.13 MB`، محفوظ خارج Git).
     - السجل النهائي نظيف ويشمل كامل عناصر المخطط: الجداول الأحد عشر مع صفوفها (`AUDIT_LOG` 6 صفوف، `TRANSACTION` 16 صفاً بعد تجربة B7، `LOAN_PAYMENT` 12، ...)، والكائنات البرمجية `FUNCTION` و`PROCEDURE` و`VIEW` وقوادح `TABLE/TRIGGER` و`VIEW/TRIGGER` (`INSTEAD OF`)، والفهارس (بما فيها الفهارس التنازلية الوظيفية)، والقيود والتعليقات وأعمدة `IDENTITY` والحصص والإحصاءات.
     - (ملاحظة تاريخية: المحاولة الأولى بحساب `HOMEWORKU` فشلت بـ `ORA-02391` وتركت الجدول المؤقت `HOMEWORKU.SYS_EXPORT_SCHEMA_01` الذي حُذف لاحقاً؛ أما السجل والمخرجات المعروضة هنا فهي من التشغيل النهائي النظيف بعد اكتمال المخطط.)
3. **النسخ الفيزيائي بـ RMAN (`06_rman_backup.rman`):**
   - السكربت جاهز (`CONFIGURE CONTROLFILE AUTOBACKUP ON;`, `BACKUP AS COMPRESSED BACKUPSET TABLESPACE HOMEWORKTS;`, `LIST BACKUP ... SUMMARY;`, `REPORT SCHEMA;`).
   - **قيد الصورة `slim`:** صورة `gvenzl/oracle-free:23.9-slim` تحذف الملف التنفيذي `rman` من `$ORACLE_HOME/bin`. عند التكامل النهائي (**G6**) يُشغَّل السكربت على الصورة الكاملة `gvenzl/oracle-free:23.9` أو تثبيت Oracle كامل.

**الكود:** `sql/02_muhammad/06_backup_precheck.sql`، `06_datapump_export.cmd`، `06_rman_backup.rman`.
**المخرجات:** `A9_log_mode.txt`، `A9_segments_by_tablespace.txt`، `A9_datapump_export.log` (+ نسخ `.png`).

---

## B8 — تحليل الجداول والحقول المناسبة لـ Bitmap Indexes

**السؤال الأصلي:**
> حدد الجداول والحقول الممكن بناء Indexes Bitmap عليها مع توضيح الأسباب.

### ما هو Bitmap Index؟
يخزن **مصفوفة بتّات (Bitmap)** لكل قيمة مميّزة في العمود (بت لكل صف) بدلاً من شجرة `B-tree` من أزواج `(key, rowid)`. ينجح عند شرطين: **تعددية منخفضة (Low Cardinality)** + **عبء عمل للقراءة أساساً (OLAP / تقارير)**.

### نتائج التعددية الفعلية على البيانات التجريبية (`B8_cardinalities.txt`)

| الجدول.العمود | الفئة | عدد الصفوف | القيم الفعلية | Domain المسموح |
|---|---|---:|---:|---|
| `TRANSACTION.TRANSACTION_TYPE` | مرشّح (منخفضة) | 15 | 3 | 3 (`DEPOSIT`, `TRANSFER`, `WITHDRAWAL`) |
| `CARD.CARD_TYPE` | مرشّح (منخفضة) | 6 | 3 | 3 (`CREDIT`, `DEBIT`, `PREPAID`) |
| `CARD.CARD_STATUS` | مرشّح (منخفضة) | 6 | 3 | 4 (`ACTIVE`, `BLOCKED`, `EXPIRED`, `INACTIVE`) |
| `LOAN.APPROVAL_STATUS` | مرشّح (منخفضة) | 5 | 2 | 3 (`APPROVED`, `PENDING`, `REJECTED`) |
| `ACCOUNT.ACCOUNT_TYPE` | مرشّح (منخفضة) | 11 | 3 | 3 (`BUSINESS`, `CHECKING`, `SAVINGS`) |
| `LOAN_PAYMENT.PAYMENT_STATUS` | مرشّح (منخفضة) | 12 | 2 | 3 (`OVERDUE`, `PARTIAL`, `PAID`) |
| `EMPLOYEE.POSITION` | مرشّح (منخفضة) | 5 | 3 | قليلة (`MANAGER`, `TELLER`, `LOAN_OFFICER`) |
| `ACCOUNT.ACCOUNT_NUMBER` | غير مرشّح (فريد) | 11 | 11 | فريد (B-tree) |
| `CARD.CARD_NUMBER` | غير مرشّح (فريد) | 6 | 6 | فريد (B-tree) |
| `CUSTOMER.EMAIL` | غير مرشّح (فريد) | 6 | 6 | فريد (B-tree) |
| `EXTERNAL_CUSTOMER.IBAN_NUMBER` | غير مرشّح (عالية) | 3 | 3 | معرّف خارجي (B-tree) |

**أعمدة المفاتيح الأجنبية مثل `Customer_ID` و`Account_ID` و`Loan_ID` ليست مرشحة لـ Bitmap** رغم صغر نطاقها في البيانات التجريبية: فهي أعمدة ربط (joins) وقيود مفاتيح، والـ B-tree هو الأنسب لها.

### تحذير OLTP
**لا يُترك Bitmap Index على جداول المعاملات التشغيلية** (`TRANSACTION`, `ACCOUNT`, `LOAN_PAYMENT`) لأن تعديل صف واحد يقفل مقطع الـ Bitmap كاملاً لتلك القيمة فيحجب العمليات المتزامنة الأخرى ويزيد كلفة الصيانة؛ بل يقتصر استخدامه على نسخة تقارير/مستودع بيانات للقراءة فقط.

### نتيجة العرض التجريبي الفعلية (`B8_bitmap_demo_plan.txt` / `.png`)
- **الخطة الافتراضية (دون تلميح):** `TABLE ACCESS FULL | TRANSACTION` (`Cost = 3`) لأن الجدول صغير (15 صفاً).
- **الخطة بالتلميح `/*+ INDEX(transaction BIX_TXN_TYPE_DEMO) */`:**
  - `BITMAP INDEX SINGLE VALUE | BIX_TXN_TYPE_DEMO` (`access("TRANSACTION_TYPE"='DEPOSIT')`)
  - `BITMAP CONVERSION TO ROWIDS`
  - `TABLE ACCESS BY INDEX ROWID BATCHED | TRANSACTION` (`filter("AMOUNT">100)`, `Cost = 5`)
- **النتيجة:** `DEPOSIT_OVER_100_COUNT = 4`، وحُذف الفهرس التجريبي في نهاية السكربت (`REMAINING_DEMO_INDEXES = 0`).

**الكود:** `sql/02_muhammad/07_bitmap_demo.sql`.
**المخرجات:** `B8_cardinalities.txt`، `B8_bitmap_demo_plan.txt` (+ نسخ `.png`).
