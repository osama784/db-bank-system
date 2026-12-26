# الملاحق

تضم الملاحق خمسة أجزاء مكمّلة للتقرير: (أ) الكود الكامل حرفياً لكل ملفات SQL وCMD وRMAN في المستودع، (ب) فهرس كامل لملفات المخرجات الحقيقية، (ج) دليل التشغيل على لابتوب المناقشة، (د) جدول الأخطاء والأكواد (أخطاء Oracle التي واجهتنا وأكواد التطبيق الخاصة)، وأخيراً ملاحظة حول إعادة توليد التقرير. جميع ملفات الكود معروضة كما هي في المستودع دون تعديل (تُلفّ الأسطر الطويلة تلقائياً للعرض فقط).

## ملحق أ — الكود الكامل للمشروع

### أ.1 كود البيئة والمخطط (`sql/01_osama/`)

#### `sql/01_osama/01_environment.sql` — الكود الكامل

{{CODE:app-env|sql/01_osama/01_environment.sql|-|-|الكود الكامل لملف البيئة: A1، A4، A5، A6 — `sql/01_osama/01_environment.sql`}}

#### `sql/01_osama/01b_part2_grants.sql` — الكود الكامل

{{CODE:app-grants|sql/01_osama/01b_part2_grants.sql|-|-|الكود الكامل لمنح صلاحيات الجزء الثاني — `sql/01_osama/01b_part2_grants.sql`}}

#### `sql/01_osama/02_schema.sql` — الكود الكامل

{{CODE:app-schema|sql/01_osama/02_schema.sql|-|-|الكود الكامل لمخطط قاعدة البيانات: الجداول والقيود والتعليقات السبعة والسبعين — `sql/01_osama/02_schema.sql`}}

#### `sql/01_osama/test_schema.sql` — الكود الكامل

{{CODE:app-testschema|sql/01_osama/test_schema.sql|-|-|الكود الكامل لاختبارات المخطط: الأعداد والقيود والهويات و16 اختبار سلوك — `sql/01_osama/test_schema.sql`}}

### أ.2 كود البذور والأمان والنسخ الاحتياطي وBitmap (`sql/02_muhammad/`)

#### `sql/02_muhammad/03_seed_data.sql` — الكود الكامل

{{CODE:app-seed|sql/02_muhammad/03_seed_data.sql|-|-|الكود الكامل لتحميل البيانات التجريبية وكتلة التحقق — `sql/02_muhammad/03_seed_data.sql`}}

#### `sql/02_muhammad/04_role_and_grants.sql` — الكود الكامل

{{CODE:app-rolegrants|sql/02_muhammad/04_role_and_grants.sql|-|-|الكود الكامل لإنشاء HOMEWORK_OTHER والدور HOMEWORK_ROLE والمنح (A7) — `sql/02_muhammad/04_role_and_grants.sql`}}

#### `sql/02_muhammad/04_role_tests.sql` — الكود الكامل

{{CODE:app-roletests|sql/02_muhammad/04_role_tests.sql|-|-|الكود الكامل لاختبارات الدور الإيجابية والسلبية (A7) — `sql/02_muhammad/04_role_tests.sql`}}

#### `sql/02_muhammad/05_redo_log.sql` — الكود الكامل

{{CODE:app-redo|sql/02_muhammad/05_redo_log.sql|-|-|الكود الكامل لتبديل Redo Log وعرض الحالة قبل/بعد (A8) — `sql/02_muhammad/05_redo_log.sql`}}

#### `sql/02_muhammad/06_backup_precheck.sql` — الكود الكامل

{{CODE:app-precheck|sql/02_muhammad/06_backup_precheck.sql|-|-|الكود الكامل للفحص المسبق للنسخ الاحتياطي وإنشاء دليل النسخ (A9) — `sql/02_muhammad/06_backup_precheck.sql`}}

#### `sql/02_muhammad/06_datapump_export.cmd` — الكود الكامل

{{CODE:app-expdp|sql/02_muhammad/06_datapump_export.cmd|-|-|الكود الكامل لسكربت Data Pump الذي يصدّر مخطط HOMEWORKU بحساب SYSTEM مع السجل (A9) — `sql/02_muhammad/06_datapump_export.cmd`}}

#### `sql/02_muhammad/06_rman_backup.rman` — الكود الكامل

{{CODE:app-rman|sql/02_muhammad/06_rman_backup.rman|-|-|الكود الكامل لسكربت RMAN للنسخ الفيزيائي لمساحة HOMEWORKTS (A9) — `sql/02_muhammad/06_rman_backup.rman`}}

#### `sql/02_muhammad/07_bitmap_demo.sql` — الكود الكامل

{{CODE:app-bitmap|sql/02_muhammad/07_bitmap_demo.sql|-|-|الكود الكامل لتحليل التعددية والعرض التجريبي لفهرس Bitmap (B8) — `sql/02_muhammad/07_bitmap_demo.sql`}}

### أ.3 كود الحسابات والتحويلات والبطاقات والجمود (`sql/03_alaa/`)

#### `sql/03_alaa/08_accounts_plsql.sql` — الكود الكامل

{{CODE:app-accounts|sql/03_alaa/08_accounts_plsql.sql|-|-|الكود الكامل للدالة F_CUSTOMER_NET_BALANCE والإجراءين P_TRANSFER_FUNDS وP_CARD_PAYMENT والقادح TRG_TXN_CARD_CHECK (B1–B3) — `sql/03_alaa/08_accounts_plsql.sql`}}

#### `sql/03_alaa/08_accounts_tests.sql` — الكود الكامل

{{CODE:app-accounttests|sql/03_alaa/08_accounts_tests.sql|-|-|الكود الكامل لاختبارات B1–B3 (استعلام B1 ثم اختبارات التحويل والبطاقة) — `sql/03_alaa/08_accounts_tests.sql`}}

#### `sql/03_alaa/09_deadlock_demo.sql` — الكود الكامل

{{CODE:app-deadlock|sql/03_alaa/09_deadlock_demo.sql|-|-|الكود الكامل للإجراء التجريبي P_TRANSFER_NAIVE_DEMO ودليل الجلستين (B11) — `sql/03_alaa/09_deadlock_demo.sql`}}

### أ.4 كود القروض والدفعات وتقرير المخاطر (`sql/04_yassin/`)

#### `sql/04_yassin/10_loans_plsql.sql` — الكود الكامل

{{CODE:app-loans|sql/04_yassin/10_loans_plsql.sql|-|-|الكود الكامل للقادح TRG_LOAN_PAYMENT_BI والمنظور V_CUSTOMER_LOAN_PAYMENTS وقادح TRG_V_CLP_INS (B4–B5) — `sql/04_yassin/10_loans_plsql.sql`}}

#### `sql/04_yassin/10_loans_tests.sql` — الكود الكامل

{{CODE:app-loanstests|sql/04_yassin/10_loans_tests.sql|-|-|الكود الكامل لاختبارات B4 وB5 — `sql/04_yassin/10_loans_tests.sql`}}

#### `sql/04_yassin/11_risk_report.sql` — الكود الكامل

{{CODE:app-risk|sql/04_yassin/11_risk_report.sql|-|-|الكود الكامل لتقرير المخاطر والفهرس المغطي وخطتي التنفيذ (B10) — `sql/04_yassin/11_risk_report.sql`}}

### أ.5 كود التدقيق والتحسين والمراقبة (`sql/05_amjad/`)

#### `sql/05_amjad/12_audit_log.sql` — الكود الكامل

{{CODE:app-audit|sql/05_amjad/12_audit_log.sql|-|-|الكود الكامل لجدول AUDIT_LOG والقوادح العشرة TRG_AUDIT_* (B6) — `sql/05_amjad/12_audit_log.sql`}}

#### `sql/05_amjad/12_audit_tests.sql` — الكود الكامل

{{CODE:app-audittests|sql/05_amjad/12_audit_tests.sql|-|-|الكود الكامل لاختبارات B6 وB7 (مثال الحساب ومسار العمل واستعلام الزيادة > 10000) — `sql/05_amjad/12_audit_tests.sql`}}

#### `sql/05_amjad/13_daily_query_tuning.sql` — الكود الكامل

{{CODE:app-tuning|sql/05_amjad/13_daily_query_tuning.sql|-|-|الكود الكامل لتحسين الاستعلام اليومي: الخطتان قبل/بعد وفهرس IX_LOAN_PAYMENT_CUST_DATE (B9) — `sql/05_amjad/13_daily_query_tuning.sql`}}

#### `sql/05_amjad/14_controlfile_check.sql` — الكود الكامل

{{CODE:app-controlfile|sql/05_amjad/14_controlfile_check.sql|-|-|الكود الكامل لفحص ملفات التحكم عند MOUNT وإعادة الفتح (A2) — `sql/05_amjad/14_controlfile_check.sql`}}

#### `sql/05_amjad/15_memory_components.sql` — الكود الكامل

{{CODE:app-memory|sql/05_amjad/15_memory_components.sql|-|-|الكود الكامل لاستعلامات مكونات الذاكرة (A3) — `sql/05_amjad/15_memory_components.sql`}}

> ملفات `render_outputs.py` الخمسة (أدوات تحويل النصوص الملتقطة إلى صور `.png` باستخدام Pillow) موجودة في المجلدات نفسها، ولم تُدرج لتوفير المساحة؛ وهي أدوات مساعدة لا تؤثر في منطق قاعدة البيانات. كما أن ملف `sql/00_INSTALL_RUNBOOK.md` كامل في المستودع ويُلخَّص في الفصل الخامس.

## ملحق ب — فهرس المخرجات الحقيقية

يعرض {{REF:tbl-outputs}} جميع ملفات المخرجات في مجلد `outputs/` مجموعةً حسب العضو والاسم الأساسي: لكل مجموعة ملفها النصي (`.txt` أو `.log` أو `.md`) وصورتها `.png` بالاسم نفسه إن وُجدت. الصور والأسماء كما هي في المستودع، والوصف يبيّن المهمة التي تخدمها.

{{OUTPUTINDEX}}

## ملحق ج — دليل التشغيل على لابتوب المناقشة

يُشغَّل المشروع على لابتوب واحد جاهز دون اتصال بالإنترنت إذا لزم الأمر، بشرط توفّر Docker Desktop وصورة `gvenzl/oracle-free:23.9-slim` (أو اتصال مسبق بسحبها) والحجم `oracle-bank-data`. الخطوات المقترحة للعرض العملي:

{{TCAP:tbl-demo|دليل التشغيل العملي على لابتوب المناقشة: الخطوات والأوامر والمتوقع.}}
| # | الخطوة | الأمر / الإجراء | المتوقع |
|---:|---|---|---|
| 1 | تشغيل الحاوية | `docker start oracle-bank` ثم انتظار ظهور `DATABASE IS READY TO USE!` في `docker logs -f oracle-bank` أو تجربة الاتصال | الحاوية `running` والقاعدة `FREEPDB1` بحالة `READ WRITE` |
| 2 | التحقق من الحالة | `docker ps` ثم `docker exec -i oracle-bank sqlplus -S "homeworku/Homework2026@//localhost:1521/FREEPDB1"` ثم `SELECT name, open_mode FROM v$pdbs;` (أو عبر SQL Developer على `localhost:1522/FREEPDB1`) | PDB مفتوحة؛ الجداول العشرة + `AUDIT_LOG` ظاهرة لـ `homeworku` |
| 3 | فتح التقرير | فتح `report/System-Management-Bank-Report.pdf` (نسخة للعرض) و`report/System-Management-Bank-Report.docx` (نسخة Word) | التقرير كامل مع جدول المحتويات والأرقام |
| 4 | العرض العملي A6/A7 | الاتصال بـ `homeworku` وتنفيذ `SELECT * FROM session_roles; SELECT * FROM homework_other.branch_targets;` | `HOMEWORK_ROLE` و3 صفوف من جدول المخطط الآخر |
| 5 | B1 | `SELECT c.customer_id, c.first_name \|\| ' ' \|\| c.last_name AS name, F_CUSTOMER_NET_BALANCE(c.customer_id) AS net FROM customer c ORDER BY c.customer_id;` | 23000، −2600، 23500، 17700، 7600، 5000 |
| 6 | B2 / B3 | استدعاء `P_TRANSFER_FUNDS(101, 102, 500);` أو `P_CARD_PAYMENT('4111222233334441','123',101,120);` ثم `SELECT account_id, balance FROM account WHERE account_id IN (101,102); ROLLBACK;` | الرصيد يتغير مؤقتاً ثم يعود بـ `ROLLBACK` (101=25000، 102=8000) |
| 7 | B4 / B5 | إدخال دفعة عبر `V_CUSTOMER_LOAN_PAYMENTS` ثم `ROLLBACK` (انظر `10_loans_tests.sql`) | حساب المتبقي والحالة والخصم مرة واحدة |
| 8 | B6 / B7 | `SELECT audit_id, table_name, operation_type, record_id FROM audit_log ORDER BY audit_id;` ثم استعلام B7 من `12_audit_tests.sql` | 6 صفوف مثبَّتة؛ استعلام B7 يعيد صف `Audit_ID = 10` (102: 8000 ← 23000) |
| 9 | B8 / B9 / B10 | إعادة تنفيذ `07_bitmap_demo.sql` أو `13_daily_query_tuning.sql` أو عرض `outputs/.../EXPLAIN` المحفوظة | الخطط: Bitmap بالتلميح، RANGE SCAN بلا SORT، والفهرس المغطي Cost 9 |
| 10 | B11 (اختياري، جلستان) | جلستان `homeworku`: الجلسة A `EXEC P_TRANSFER_NAIVE_DEMO(101, 102, 500, 12);` ثم الجلسة B بعد 2–3 ث `EXEC P_TRANSFER_NAIVE_DEMO(102, 101, 300, 12);` ثم `ROLLBACK` في الجلستين | `ORA-00060` في إحدى الجلستين والأخرى تكمل؛ ثم المسار المصحح بـ `P_TRANSFER_FUNDS` |
| 11 | نسخ احتياطي سريع (اختياري) | `docker exec -i oracle-bank sqlplus -S "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1" as sysdba "@/work/sql/02_muhammad/06_backup_precheck.sql"` ثم `cmd /c "sql\02_muhammad\06_datapump_export.cmd"` بعد ضبط `SYS_PASSWORD` | سجل Data Pump مكتمل (يتطلب كتابة داخل الحاوية) |

**تنبيهات تشغيلية:** (1) لا تُعِد تشغيل `03_seed_data.sql` أو `02_schema.sql` أثناء العرض إلا إذا كنت تقبل إعادة تهيئة المخطط وإعادة المراحل؛ لإعادة الحالة الأصلية للبذور (101=25000، 102=8000) بعد تجربة B7 استخدم إعادة المراحل من المرحلة 2. (2) السكربتات التي تكتب مخرجات `SPOOL` تحتاج ربط `/work` بالمستودع؛ إن لم يكن الربط موجوداً فانسخ الملفات أو نفّذ الأوامر يدوياً. (3) كلمة مرور `SYS`/`SYSTEM` محلية وغير موجودة في المستودع؛ ضعها في متغير `SYS_PASSWORD` عند الحاجة. (4) جميع ملفات المخرجات والصور متوفرة محلياً في `outputs/` فلا يحتاج العرض إلى قاعدة البيانات لعرض النتائج.

## ملحق د — جدول الأخطاء والأكواد

### د.1 أخطاء Oracle التي واجهت المشروع

{{TCAP:tbl-ora-errors|أخطاء Oracle الفعلية التي ظهرت أثناء التنفيذ أو الاختبار: الرسالة، المهمة، المعنى، والمعالجة.}}
| الخطأ | المهمة | المعنى | المعالجة المتبعة |
|---|---|---|---|
| `ORA-32774` | A1 | أكثر من ملف بيانات لمساحة BIGFILE | تحديد `SMALLFILE` صراحةً |
| `ORA-01031` | A6 / A7 | صلاحيات غير كافية (إنشاء جدول بهوية بلا `CREATE SEQUENCE`؛ `ALTER TABLE` على مخطط آخر) | منح `CREATE SEQUENCE`؛ والاختبار السلبي يوثّق الرفض |
| `ORA-00990` | A7 | `CREATE INDEX` ليست صلاحية نظام صالحة | عدم منحها؛ المالك ينشئ فهارس على جداوله |
| `ORA-00942` | A7 | جدول أو منظور غير موجود (أو لا صلاحية عليه) | اختبار سلبي مقصود (`secret_table`، `branch_targets` بعد `SET ROLE NONE`) |
| `ORA-41900` | A7 | لا صلاحية INDEX على جدول مخطط آخر (23ai) | اختبار سلبي مقصود وبديل `ORA-01031` في الإصدارات الأقدم |
| `ORA-65040` | A8 | العملية غير مسموحة داخل PDB | تنفيذ `05_redo_log.sql` من جذر CDB |
| `ORA-00904` | A8 | `NEXT_TIME` غير موجود في `V$LOG_HISTORY` | استخدام `FIRST_CHANGE#` و`NEXT_CHANGE#` |
| `ORA-02391` | A9 | تجاوز حد الجلسات المتزامنة (`SESSIONS_PER_USER = 2`) أثناء Data Pump | تنفيذ `expdp` بحساب `SYSTEM` مع `SCHEMAS=HOMEWORKU` |
| `ORA-01017` | A5 | بيانات دخول خاطئة | اختبار القفل: 3 محاولات خاطئة مقصودة |
| `ORA-28000` | A5 | الحساب مقفل | المحاولة الرابعة بعد 3 محاولات خاطئة |
| `ORA-12514` | A2 | الخدمة غير مسجّلة لدى المستمع | متوقع أثناء `MOUNT` ثم زال بعد `ALTER DATABASE OPEN` |
| `ORA-02290` | A10 / B2 | خرق قيد CHECK | اختبارات سلبية مقصودة (`CK_ACCOUNT_BALANCE`، `CK_TXN_*`، ...) |
| `ORA-00001` | A10 | خرق قيد UNIQUE | اختبار سلبي مقصود (رقم حساب مكرر) |
| `ORA-02292` | A10 | خرق مفتاح أجنبي عند الحذف | اختبار سلبي مقصود (حذف فرع مرتبط بحساب) |
| `ORA-00060` | B11 | جمود بين جلستين | تجربة مقصودة في المسار الساذج؛ الحل بترتيب الأقفال التصاعدي |
| `ORA-04091` | D13 | الجدول المتحوّل (نظرياً مع `INSERT ... SELECT`) | الالتزام بالإدخال أحادي الصف `INSERT ... VALUES` |
| `PLS-00684` | B6 | خطأ في إسناد `JSON_OBJECT(... RETURNING CLOB)` مباشرة إلى متغير PL/SQL | استخدام `SELECT JSON_OBJECT(...) INTO ... FROM dual` |
| `ORA-06512` | B11 | تتبع المكدس (Stack trace) بعد `ORA-00060` في `P_TRANSFER_NAIVE_DEMO` | جزء من رسالة الجمود الموثقة |

### د.2 أكواد أخطاء التطبيق (RAISE_APPLICATION_ERROR)

{{TCAP:tbl-app-errors|أكواد الأخطاء الخاصة بتطبيق البنك كما رفعتها وحدات PL/SQL: الرمز، المهمة، والمعنى.}}
| الرمز | المهمة | المعنى |
|---:|---|---|
| `-20001` | B1 | العميل غير موجود (`F_CUSTOMER_NET_BALANCE`). |
| `-20010` | B2 / B3 | المبلغ غير صالح (`NULL` أو ≤ 0) — تحويل أو دفع. |
| `-20011` | B2 | الحساب المرسل والمستقبل متطابقان. |
| `-20012` | B2 | الحساب المرسل غير موجود (أو `NULL`). |
| `-20013` | B2 / B3 | الرصيد غير كافٍ. |
| `-20014` | B2 / B3 | الحساب المستقبل غير موجود (أو `NULL`) / الحساب غير موجود في الدفع. |
| `-20015` | B3 | البطاقة غير موجودة. |
| `-20016` | B3 | رمز `CVV` غير صحيح. |
| `-20017` | B3 | البطاقة منتهية الصلاحية (`Expiration_Date < TRUNC(SYSDATE)`). |
| `-20018` | B3 | حالة البطاقة ليست `ACTIVE` (مثل `BLOCKED`). |
| `-20019` | B3 | البطاقة لا تطابق الحساب أو صاحبها لا يملك الحساب. |
| `-20020` | B4 | القرض غير موجود أو غير معتمد (`PENDING`/`REJECTED`). |
| `-20021` | B4 / B5 | العميل لا يطابق صاحب القرض. |
| `-20022` | B4 / B5 | الحساب غير موجود أو غير مملوك للعميل. |
| `-20023` | B4 | رصيد الحساب غير كافٍ لدفعة القرض. |
| `-20024` | B4 / B5 | مبلغ الدفعة يتجاوز المتبقي على القرض. |
| `-20025` | B4 | تاريخ الدفعة أقدم من آخر دفعة مسجلة للقرض. |
| `-20026` | B4 | مبلغ الدفعة غير صالح (`NULL` أو ≤ 0). |
| `ORA-00060` | B11 | رسالة Oracle للجمود (ليست كود تطبيق). |

## ملحق هـ — إعادة توليد التقرير

أُعدّ هذا التقرير آلياً من مستودع المشروع لضمان قابلية التكرار والتدقيق: المحتوى العربي منظّم في ملفات `report/content/*.md`، ومولّد التقرير `report/build_report.py` يقرأ هذه الملفات ويستدعي الكود حرفياً من `sql/**` والصور من `outputs/**` ويبني قاموس البيانات من `sql/01_osama/02_schema.sql`، ثم يُنتج `report/System-Management-Bank-Report.docx`. بعدها يُشغَّل `report/export_pdf.ps1` عبر Microsoft Word (COM) لتحديث حقول `TOC` و`PAGE` و`NUMPAGES` وحفظ DOCX وتصدير `report/System-Management-Bank-Report.pdf`. مخطط ERD (`report/assets/erd.png`) مُولَّد بالسكربت `report/make_erd.py` من مخطط `02_schema.sql`، والشعاران (`report/assets/Damas_univ.jpg` و`report/assets/IT.png`) منسوخان من أصول المشروع. أداة الفحص `report/qa_report.py` تتحقق آلياً من وجود جميع المهام والمكوّنات المطلوبة في نص PDF وتُصيّر الصفحات لمراجعتها بصرياً صفحةً بصفحة. بهذه الطريقة يمكن إعادة توليد التقرير كاملاً بأمرين:

{{CODEBLOCK:code-rebuild-report|أمرا إعادة توليد التقرير النهائي (DOCX ثم تحديث الحقول وتصدير PDF) من جذر المستودع}}

```powershell
python report\make_erd.py
python report\build_report.py
powershell -NoProfile -ExecutionPolicy Bypass -File report\export_pdf.ps1
```

