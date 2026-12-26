# القسم الأول — إعداد بيئة Oracle وبناء المخطط (أسامة)

> **الخطوة 1 — بوابة G1.** الأسئلة المغطّاة: **A1، A4، A5، A6، A10**.
> الملفات: `sql/01_osama/01_environment.sql` (A1, A4, A5, A6)، `sql/01_osama/02_schema.sql` (A10)، `sql/01_osama/test_schema.sql` (التحقق)، `sql/00_INSTALL_RUNBOOK.md` (دليل التشغيل وإعادة البناء من الصفر).
> المخرجات: `outputs/01_osama/A1_tablespace_created.txt`، `A4_temp_default.txt`، `A5_profile_limits.txt`، `A5_lockout_proof.txt`، `A6_user_properties.txt`، `A6_user_quota.txt`، `A6_user_privs.txt`، `A6_connect_test.txt`، `A10_tables_list.txt`، `A10_constraints_summary.txt`، `A10_identity_columns.txt`، `A10_constraint_tests.txt`.
> **صور المخرجات:** لكل ملف نصي أعلاه نسخة صورة قابلة للقراءة بالاسم نفسه بامتداد `.png` (مثل `A1_tablespace_created.png`) وُلِّدت من ملفات النص الحقيقية بواسطة `sql/01_osama/render_outputs.py` — يمكن إدراجها مباشرة كأشكال في التقرير النهائي.

---

## 1. بيئة التنفيذ

| البند | القيمة |
|---|---|
| نظام إدارة القواعد | Oracle Database 23ai Free — الإصدار 23.0.0.0.0 (SQL*Plus 23.9.0.25.07) |
| الصورة والحاوية | `gvenzl/oracle-free:23.9-slim` داخل Docker، الحاوية `oracle-bank` |
| التخزين الدائم | Volume باسم `oracle-bank-data` مربوط بالمسار `/opt/oracle/oradata` داخل الحاوية |
| الشبكة | منفذ المضيف **1522** ← منفذ الحاوية 1521 (`-p 1522:1521`)؛ لأن المنفذ 1521 على الجهاز مشغول بخدمة Oracle XE محلية (`OracleXETNSListener`) |
| قاعدة البيانات / PDB | CDB: `FREE` — PDB والخدمة: **`FREEPDB1`** — الترميز: `AL32UTF8` |
| مجلد ملفات البيانات | `/opt/oracle/oradata/FREE/FREEPDB1` (يُعرَّف مرة واحدة في أعلى `01_environment.sql`) |
| وضع الأرشفة | `ARCHIVELOG` (فُعِّل في هذه الخطوة استعداداً للمهمة A9: النسخ الاحتياطي بـ RMAN) |
| تحديد الموارد | `RESOURCE_LIMIT = TRUE` (SPFILE, SCOPE=BOTH) |
| الحساب الرئيسي | `homeworku / Homework2026` — المخطط `HOMEWORKU` |

**ملاحظة حول الصورة:** الوسم المتحرك `23-slim` (و`latest`) أصبح يشير حالياً إلى Oracle **26ai** (23.26.4)؛ لذلك تم تثبيت الوسم **`23.9-slim`** لأنه أحدث وسم يمثل Oracle Database **23ai** فعلياً (كما هو مطلوب في الوظيفة). يجب إبقاء الوسم مثبتاً وعدم استخدام `latest`.

**طريقة التنفيذ:** تُنفَّذ سكربتات A1/A4/A5/A6 بصلاحية SYSDBA على الـ PDB `FREEPDB1` من داخل الحاوية، وتُنفَّذ سكربتات A10 والتحقق باسم `homeworku`. تُلتقط المخرجات تلقائياً بأوامر `SPOOL` إلى المجلد `/work/outputs/01_osama/` (حيث `/work` هو جذر المستودع مربوطاً داخل الحاوية). التفاصيل الكاملة وأوامر إعادة البناء في `sql/00_INSTALL_RUNBOOK.md`.

---

## A1 — إنشاء الجدول المكاني (Tablespace) باسم `homeworkts`

**السؤال الأصلي:**
> تعريف TableSpace باسم homeworkts حجمه 1000MB مؤلف من ثلاثة ملفات معطيات DataFile مع تفعيل خاصية التمدد التلقائي بزيادة 10 MB حتى حد أقصى 2000 MB.

**المطلوب:** Tablespace دائم باسم `HOMEWORKTS` حجمه 1000 MB موزعة على ثلاثة Datafiles، كل ملف بتمدد تلقائي 10 MB وبحد أقصى 2000 MB.

**الشرح:**
- أُنشئ الجدول المكاني بالأمر `CREATE SMALLFILE TABLESPACE homeworkts DATAFILE ...` مع ثلاثة ملفات: `homeworkts01.dbf` (400M) + `homeworkts02.dbf` (300M) + `homeworkts03.dbf` (300M) = **1000 MB**، وكل ملف بخاصية `AUTOEXTEND ON NEXT 10M MAXSIZE 2000M`.
- الملفات توضع داخل مجلد بيانات الـ PDB في الحاوية: `/opt/oracle/oradata/FREE/FREEPDB1/` (داخل الـ Volume الدائم)، والمسار معرَّف في **مكان واحد** أعلى السكربت (`DEFINE data_dir = ...`) وتُستخدم قيمة `^data_dir` في كل موضع.
- السكربت محمي بـ PL/SQL: يفحص `DBA_TABLESPACES` أولاً، فإن كان الجدول المكاني موجوداً يتخطى الإنشاء ويطبع رسالة، لذلك إعادة تشغيله آمنة ولا تسبب أخطاء.
- بعد الإنشاء نتحقق من القاموس: `DBA_DATA_FILES` (عدد الملفات وأحجامها وخاصية التمدد وحدوده) و`DBA_TABLESPACES` (النوع والحالة).

**الكود (`sql/01_osama/01_environment.sql` — الجزء الخاص بـ A1):**

```sql
-- Datafile directory: the SINGLE place to change (set once at the top of the script)
SET DEFINE ^
DEFINE data_dir = /opt/oracle/oradata/FREE/FREEPDB1

DECLARE
  c_data_dir CONSTANT VARCHAR2(128) := '^data_dir';
  v_n        NUMBER;
  v_sql      VARCHAR2(1000);
BEGIN
  SELECT COUNT(*) INTO v_n FROM dba_tablespaces WHERE tablespace_name = 'HOMEWORKTS';
  IF v_n > 0 THEN
    DBMS_OUTPUT.PUT_LINE('[A1] HOMEWORKTS already exists - CREATE TABLESPACE skipped (re-run safe).');
  ELSE
    -- On Oracle Database Free 23ai, CREATE TABLESPACE defaults to a BIGFILE
    -- tablespace (verified on 23.9), which accepts only one datafile
    -- (ORA-32774). SMALLFILE is stated explicitly to allow three datafiles.
    v_sql := 'CREATE SMALLFILE TABLESPACE homeworkts DATAFILE '
          || '''' || c_data_dir || '/homeworkts01.dbf'' SIZE 400M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M, '
          || '''' || c_data_dir || '/homeworkts02.dbf'' SIZE 300M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M, '
          || '''' || c_data_dir || '/homeworkts03.dbf'' SIZE 300M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M';
    EXECUTE IMMEDIATE v_sql;
    DBMS_OUTPUT.PUT_LINE('[A1] Executed: CREATE SMALLFILE TABLESPACE homeworkts DATAFILE');
    DBMS_OUTPUT.PUT_LINE('       ' || c_data_dir || '/homeworkts01.dbf  SIZE 400M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M');
    DBMS_OUTPUT.PUT_LINE('       ' || c_data_dir || '/homeworkts02.dbf  SIZE 300M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M');
    DBMS_OUTPUT.PUT_LINE('       ' || c_data_dir || '/homeworkts03.dbf  SIZE 300M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M');
    DBMS_OUTPUT.PUT_LINE('[A1] Tablespace HOMEWORKTS created (400M + 300M + 300M = 1000 MB).');
  END IF;
END;
/

-- Proof 1: datafiles (size in MB, autoextend, NEXT, MAX)
SELECT f.file_name,
       ROUND(f.bytes / 1048576, 2)                              AS size_mb,
       f.autoextensible,
       ROUND(f.increment_by * t.block_size / 1048576, 2)        AS next_mb,
       ROUND(f.maxbytes / 1048576, 2)                           AS max_mb
FROM   dba_data_files f
JOIN   dba_tablespaces t ON t.tablespace_name = f.tablespace_name
WHERE  f.tablespace_name = 'HOMEWORKTS'
ORDER  BY f.file_id;

-- Proof 2: total initial size = 1000 MB, 3 datafiles, all autoextend
SELECT COUNT(*)                                                   AS datafile_count,
       ROUND(SUM(f.bytes) / 1048576, 2)                           AS total_size_mb,
       MIN(f.autoextensible)                                      AS all_autoextend,
       ROUND(MIN(f.increment_by * t.block_size) / 1048576, 2)     AS next_mb_each,
       ROUND(MAX(f.maxbytes) / 1048576, 2)                        AS max_mb_each
FROM   dba_data_files f
JOIN   dba_tablespaces t ON t.tablespace_name = f.tablespace_name
WHERE  f.tablespace_name = 'HOMEWORKTS';

-- Proof 3: DBA_TABLESPACES
SELECT tablespace_name, contents, status, block_size, logging,
       extent_management, allocation_type, segment_space_management
FROM   dba_tablespaces
WHERE  tablespace_name = 'HOMEWORKTS';
```

**المخرجات:** `outputs/01_osama/A1_tablespace_created.txt`
- يعرض الأمر المنفَّذ ثم `DBA_DATA_FILES`: ثلاثة ملفات بأحجام **400.00 / 300.00 / 300.00 MB**، `AUTOEXTENSIBLE = YES`، `NEXT_MB = 10.00`، `MAX_MB = 2000.00` لكل ملف.
- ملخص: `DATAFILE_COUNT = 3`، `TOTAL_SIZE_MB = 1000`، `ALL_AUTOEXTEND = YES`، `NEXT_MB_EACH = 10`، `MAX_MB_EACH = 2000`.
- `DBA_TABLESPACES`: `HOMEWORKTS — PERMANENT — ONLINE — BLOCK_SIZE 8192 — LOGGING — LOCAL — SYSTEM — AUTO`.

**ملاحظات/قرارات تصميمية:**
- استُخدمت `CREATE SMALLFILE TABLESPACE` صراحةً: في Oracle Database Free 23ai (المُتحقَّق على 23.9) القيمة الافتراضية لـ `CREATE TABLESPACE` هي **BIGFILE** الذي لا يقبل إلا ملفاً واحداً، ومحاولة إنشاء الجدول بثلاثة ملفات تعطي `ORA-32774: more than one file was specified for bigfile tablespace`؛ لذلك كان تحديد `SMALLFILE` ضرورياً لتحقيق شرط «ثلاثة ملفات».
- التوزيع 400 + 300 + 300 = 1000 MB اختيار حر يحقق الشرط، والحد الأقصى `MAXSIZE 2000M` مطبق على **كل ملف** كما ينص السؤال.
- السكربت يعمل بصلاحية SYSDBA لأنه ينشئ Tablespace على مستوى الـ PDB.

---

## A4 — إنشاء Tablespace مؤقت بحجم 200 MB وجعله الافتراضي على مستوى قاعدة البيانات

**السؤال الأصلي:**
> إنشاء Tablespace Temporary بحجم 200MB و جعله الافتراضي على مستوى قاعدة البيانات.

**المطلوب:** Tablespace مؤقت اسمه `HOMEWORKTEMP` حجمه 200 MB، ثم جعله الافتراضي على مستوى قاعدة البيانات.

**الشرح:**
- أُنشئ الجدول المكاني المؤقت بالأمر `CREATE TEMPORARY TABLESPACE homeworktemp TEMPFILE '.../homeworktemp01.dbf' SIZE 200M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M` (ملف مؤقت واحد 200 MB مع تمدد تلقائي متسق مع A1).
- ثم يُنفَّذ `ALTER DATABASE DEFAULT TEMPORARY TABLESPACE homeworktemp` لجعله الافتراضي على مستوى قاعدة البيانات؛ هذا التغيير يتم **أونلاين** ولا يحذف الجدول المؤقت القديم `TEMP` (يبقى موجوداً لكنه لم يعد الافتراضي).
- الحماية لإعادة التشغيل: إنشاء الجدول المكاني يُتخطى إن كان موجوداً، وتنفيذ `ALTER DATABASE` يُتخطى إن كان `HOMEWORKTEMP` هو الافتراضي أصلاً (وإلا يظهر الخطأ `ORA-12907: tablespace HOMEWORKTEMP is already the default temporary tablespace`).
- يجدر الانتباه إلى أن الافتراضي الجديد يسري على **المستخدمين الذين يُنشؤون بعد ذلك** (مثل `homeworku` في A6)؛ المستخدمون الحاليون يحتفظون بجدولهم المؤقت القديم ما لم يُعدَّل لهم صراحةً.

**الكود (`sql/01_osama/01_environment.sql` — الجزء الخاص بـ A4):**

```sql
DECLARE
  c_data_dir CONSTANT VARCHAR2(128) := '^data_dir';
  v_n        NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM dba_tablespaces WHERE tablespace_name = 'HOMEWORKTEMP';
  IF v_n > 0 THEN
    DBMS_OUTPUT.PUT_LINE('[A4] HOMEWORKTEMP already exists - CREATE TEMPORARY TABLESPACE skipped (re-run safe).');
  ELSE
    EXECUTE IMMEDIATE 'CREATE TEMPORARY TABLESPACE homeworktemp TEMPFILE '''
                   || c_data_dir || '/homeworktemp01.dbf'' SIZE 200M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M';
    DBMS_OUTPUT.PUT_LINE('[A4] Executed: CREATE TEMPORARY TABLESPACE homeworktemp TEMPFILE ' || c_data_dir || '/homeworktemp01.dbf');
    DBMS_OUTPUT.PUT_LINE('       SIZE 200M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M');
    DBMS_OUTPUT.PUT_LINE('[A4] Temporary tablespace HOMEWORKTEMP created.');
  END IF;
  SELECT COUNT(*) INTO v_n
  FROM   database_properties
  WHERE  property_name = 'DEFAULT_TEMP_TABLESPACE'
  AND    property_value = 'HOMEWORKTEMP';
  IF v_n = 0 THEN
    EXECUTE IMMEDIATE 'ALTER DATABASE DEFAULT TEMPORARY TABLESPACE homeworktemp';
    DBMS_OUTPUT.PUT_LINE('[A4] Executed: ALTER DATABASE DEFAULT TEMPORARY TABLESPACE homeworktemp;');
  ELSE
    DBMS_OUTPUT.PUT_LINE('[A4] HOMEWORKTEMP is already the database default temporary tablespace - ALTER skipped (re-run safe).');
  END IF;
END;
/

-- Proof 1: DBA_TEMP_FILES
SELECT f.file_name,
       ROUND(f.bytes / 1048576, 2)                        AS size_mb,
       f.autoextensible,
       ROUND(f.increment_by * t.block_size / 1048576, 2)  AS next_mb,
       ROUND(f.maxbytes / 1048576, 2)                     AS max_mb
FROM   dba_temp_files f
JOIN   dba_tablespaces t ON t.tablespace_name = f.tablespace_name
WHERE  f.tablespace_name = 'HOMEWORKTEMP';

-- Proof 2: DBA_TABLESPACES
SELECT tablespace_name, contents, status, block_size, extent_management, allocation_type
FROM   dba_tablespaces
WHERE  tablespace_name = 'HOMEWORKTEMP';

-- Proof 3: database default temporary tablespace
SELECT property_name, property_value
FROM   database_properties
WHERE  property_name = 'DEFAULT_TEMP_TABLESPACE';
```

**المخرجات:** `outputs/01_osama/A4_temp_default.txt`
- `DBA_TEMP_FILES`: ملف واحد `/opt/oracle/oradata/FREE/FREEPDB1/homeworktemp01.dbf` بحجم **200.00 MB**، `AUTOEXTENSIBLE = YES`، `NEXT 10.00 MB`، `MAX 2000.00 MB`.
- `DBA_TABLESPACES`: `HOMEWORKTEMP — TEMPORARY — ONLINE — 8192 — LOCAL — UNIFORM`.
- `DEFAULT_TEMP_TABLESPACE = HOMEWORKTEMP`.

---

## A5 — إنشاء Profile باسم `homeworkpf`

**السؤال الأصلي:**
> إنشاء Profile باسم homeworkpf يجبر المستخدم على تغيير كلمة المرور كل 30 يوماً، ويقفل الحساب لمدة يوم واحد في حال إدخال كلمة المرور خطأ 3 مرات متتالية ويقطع اتصال المستخدم تلقائياً إذا بقي خاملاً لمدة 15 دقيقة، ويمنعه من فتح أكثر من جلستين في نفس الوقت.

**المطلوب:** Profile باسم `homeworkpf` يفرض القيود الخمسة: تغيير كلمة المرور كل 30 يوماً، القفل يوماً بعد 3 محاولات خاطئة، قطع الاتصال بعد 15 دقيقة خمول، ومنع أكثر من جلستين متزامنتين.

**الشرح:**
- يُنشأ الـ Profile بالأمر `CREATE PROFILE homeworkpf LIMIT ...` بالقيم التالية:

| القيد | القيمة | المعنى |
|---|---|---|
| `PASSWORD_LIFE_TIME` | `30` | صلاحية كلمة المرور 30 يوماً (الوحدة: يوم) |
| `PASSWORD_GRACE_TIME` | `0` | لا فترة سماح: تنتهي كلمة المرور عند اليوم 30 تماماً وتُجبر على التغيير |
| `FAILED_LOGIN_ATTEMPTS` | `3` | بعد 3 محاولات دخول فاشلة متتالية يُقفل الحساب |
| `PASSWORD_LOCK_TIME` | `1` | مدة القفل يوم واحد (الوحدة: يوم) |
| `IDLE_TIME` | `15` | قطع الجلسة الخاملة بعد 15 دقيقة (الوحدة: دقيقة) |
| `SESSIONS_PER_USER` | `2` | حد أقصى جلستان متزامنتان للمستخدم |

- يُفعَّل فرض قيود الموارد على مستوى القاعدة بالأمر `ALTER SYSTEM SET RESOURCE_LIMIT = TRUE SCOPE = BOTH`؛ بدونه لا تُطبَّق `IDLE_TIME` و`SESSIONS_PER_USER`. التنفيذ بصلاحية SYSDBA لأن الـ Profile والتغيير على مستوى القاعدة من مهام المدير.
- لم يُعدَّل الـ Profile الافتراضي `DEFAULT`؛ أُنشئ `HOMEWORKPF` فقط، ثم يُربط به المستخدم `homeworku` في A6 (وإلا لا يُستخدم الـ Profile أبداً).
- السكربت يعيد التطبيق بأمان: إن وُجد الـ Profile سابقاً يُنفَّذ `ALTER PROFILE` بنفس القيم.

**الكود (`sql/01_osama/01_environment.sql` — الجزء الخاص بـ A5):**

```sql
DECLARE
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM dba_profiles WHERE profile = 'HOMEWORKPF';
  IF v_n = 0 THEN
    EXECUTE IMMEDIATE 'CREATE PROFILE homeworkpf LIMIT '
                   || 'PASSWORD_LIFE_TIME 30 PASSWORD_GRACE_TIME 0 '
                   || 'FAILED_LOGIN_ATTEMPTS 3 PASSWORD_LOCK_TIME 1 '
                   || 'IDLE_TIME 15 SESSIONS_PER_USER 2';
    DBMS_OUTPUT.PUT_LINE('[A5] Executed: CREATE PROFILE homeworkpf LIMIT PASSWORD_LIFE_TIME 30 PASSWORD_GRACE_TIME 0');
    DBMS_OUTPUT.PUT_LINE('       FAILED_LOGIN_ATTEMPTS 3 PASSWORD_LOCK_TIME 1 IDLE_TIME 15 SESSIONS_PER_USER 2');
    DBMS_OUTPUT.PUT_LINE('[A5] Profile HOMEWORKPF created.');
  ELSE
    EXECUTE IMMEDIATE 'ALTER PROFILE homeworkpf LIMIT '
                   || 'PASSWORD_LIFE_TIME 30 PASSWORD_GRACE_TIME 0 '
                   || 'FAILED_LOGIN_ATTEMPTS 3 PASSWORD_LOCK_TIME 1 '
                   || 'IDLE_TIME 15 SESSIONS_PER_USER 2';
    DBMS_OUTPUT.PUT_LINE('[A5] Profile HOMEWORKPF already existed - limits re-applied with ALTER PROFILE.');
  END IF;
  EXECUTE IMMEDIATE 'ALTER SYSTEM SET RESOURCE_LIMIT = TRUE SCOPE = BOTH';
  DBMS_OUTPUT.PUT_LINE('[A5] Executed: ALTER SYSTEM SET RESOURCE_LIMIT = TRUE SCOPE = BOTH;');
END;
/

-- Proof 1: all limits of HOMEWORKPF
SELECT resource_name, limit
FROM   dba_profiles
WHERE  profile = 'HOMEWORKPF'
ORDER  BY resource_name;

-- Proof 2: RESOURCE_LIMIT parameter (TRUE = profile limits enforced)
SELECT name, value
FROM   v$parameter
WHERE  name = 'resource_limit';
```

**المخرجات:** `outputs/01_osama/A5_profile_limits.txt` و`outputs/01_osama/A5_lockout_proof.txt`
- `A5_profile_limits.txt`: `DBA_PROFILES` يعرض 18 صفاً للـ Profile `HOMEWORKPF` ومن ضمنها القيم المطلوبة: `FAILED_LOGIN_ATTEMPTS = 3`، `IDLE_TIME = 15`، `PASSWORD_GRACE_TIME = 0`، `PASSWORD_LIFE_TIME = 30`، `PASSWORD_LOCK_TIME = 1`، `SESSIONS_PER_USER = 2`، وبقية القيود `DEFAULT`. كما يعرض `resource_limit = TRUE` من `V$PARAMETER`.
- `A5_lockout_proof.txt` (إثبات عملي على مستخدم اختباري مؤقت `HW_TEST` أُنشئ بالـ Profile نفسه ثم حُذف بعد التجربة، دون المساس بـ `homeworku`):
  - المحاولة 1 و2 و3 بكلمة مرور خاطئة: `ORA-01017: invalid credential or not authorized; logon denied`.
  - المحاولة 4: `ORA-28000: The account is locked; login denied.`
  - حالة الحساب من `DBA_USERS`: `HW_TEST — HOMEWORKPF — LOCKED(TIMED)`.
  - بعد `ALTER USER hw_test ACCOUNT UNLOCK;` تعود الحالة `OPEN`، ثم حُذف المستخدم الاختباري.

**ملاحظات/قرارات تصميمية:**
- `PASSWORD_GRACE_TIME 0` اختيار مقصود: بعض الإصدارات تجعل فترة السماح غير محدودة افتراضياً، وهذا لا يحقق «التغيير كل 30 يوماً» تماماً؛ بجعلها `0` تنتهي كلمة المرور عند اليوم الثلاثين مباشرةً.
- `PASSWORD_LOCK_TIME 1` تعني يوماً واحداً (الوحدة في Oracle لهذا القيد هي اليوم)، و`IDLE_TIME 15` تعني 15 دقيقة (الوحدة دقيقة).

---

## A6 — إنشاء المستخدم `homeworku` وحصته وصلاحياته

**السؤال الأصلي:**
> إنشاء مستخدم جديد في قاعدة المعطيات باسم homeworku وجعل homeworkts المساحة التخزينية الافتراضية له ومنحه حصة تخزينية 100MB فقط، وكتابة الأوامر التي تتيح له صلاحية الاتصال بقاعدة البيانات وإنشاء جداول فقط.

**المطلوب:** مستخدم `homeworku` جدوله المكاني الافتراضي `homeworkts`، حصته التخزينية 100 MB فقط، وصلاحياته محصورة بالاتصال وإنشاء الجداول.

**الشرح:**
- يُنشأ المستخدم بالأمر:

```sql
CREATE USER homeworku IDENTIFIED BY Homework2026
  DEFAULT TABLESPACE homeworkts
  TEMPORARY TABLESPACE homeworktemp
  QUOTA 100M ON homeworkts
  PROFILE homeworkpf
  ACCOUNT UNLOCK;
```

- الحصة `QUOTA 100M ON homeworkts` تعني حداً صارماً قدره 104,857,600 بايت على الجدول المكاني `HOMEWORKTS`؛ عند تجاوزه يفشل أي DDL/DML جديد بالخطأ `ORA-01536: space quota exceeded for tablespace 'HOMEWORKTS'`. حجم المخطط الفعلي (الجداول + البيانات التجريبية + سجل التدقيق + الفهارس) يبقى أقل بكثير من 100 MB.
- الصلاحيات: يُمنح المستخدم **الحد الأدنى فقط** من صلاحيات النظام مباشرةً:

```sql
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE TO homeworku;
```

- **توضيح مهم بخصوص `CREATE SEQUENCE`:** المطلوب في السؤال «الاتصال وإنشاء الجداول فقط»، ومخططنا (القرار D7) يستخدم أعمدة `IDENTITY` لمفاتيحه الأساسية. في Oracle، إنشاء جدول يحوي عمود `IDENTITY` ينشئ **تسلسلاً داخلياً (sequence)** في المخطط، ولذلك يتطلب صلاحية `CREATE SEQUENCE`؛ وقد تحققنا عملياً أن منح `CREATE SESSION, CREATE TABLE` فقط يجعل أول أمر `CREATE TABLE` في السكربت يفشل بالخطأ `ORA-01031: insufficient privileges`. لذلك مُنحت `homeworku` صلاحية `CREATE SEQUENCE` إلى جانب الصلاحيتين المطلوبتين، **ولم يُمنح أي شيء آخر**: لا `UNLIMITED TABLESPACE` ولا `DBA` ولا `RESOURCE` ولا أي `CREATE ANY ...`، ولا أدوار (roles)، ولا صلاحيات على كائنات مستخدمين آخرين.
- السكربت يعيد التطبيق بأمان: إن وُجد المستخدم يُنفَّذ `ALTER USER` بنفس الخصائص (بما فيها إعادة كلمة المرور وفك القفل)، ثم يُعاد تنفيذ `GRANT`.

**الكود (`sql/01_osama/01_environment.sql` — الجزء الخاص بـ A6):**

```sql
DECLARE
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM dba_users WHERE username = 'HOMEWORKU';
  IF v_n = 0 THEN
    EXECUTE IMMEDIATE 'CREATE USER homeworku IDENTIFIED BY Homework2026 '
                   || 'DEFAULT TABLESPACE homeworkts TEMPORARY TABLESPACE homeworktemp '
                   || 'QUOTA 100M ON homeworkts PROFILE homeworkpf ACCOUNT UNLOCK';
    DBMS_OUTPUT.PUT_LINE('[A6] Executed: CREATE USER homeworku IDENTIFIED BY Homework2026');
    DBMS_OUTPUT.PUT_LINE('       DEFAULT TABLESPACE homeworkts TEMPORARY TABLESPACE homeworktemp');
    DBMS_OUTPUT.PUT_LINE('       QUOTA 100M ON homeworkts PROFILE homeworkpf ACCOUNT UNLOCK;');
    DBMS_OUTPUT.PUT_LINE('[A6] User HOMEWORKU created.');
  ELSE
    EXECUTE IMMEDIATE 'ALTER USER homeworku IDENTIFIED BY Homework2026 '
                   || 'DEFAULT TABLESPACE homeworkts TEMPORARY TABLESPACE homeworktemp '
                   || 'QUOTA 100M ON homeworkts PROFILE homeworkpf ACCOUNT UNLOCK';
    DBMS_OUTPUT.PUT_LINE('[A6] User HOMEWORKU already existed - properties reset with ALTER USER.');
  END IF;
  EXECUTE IMMEDIATE 'GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE TO homeworku';
  DBMS_OUTPUT.PUT_LINE('[A6] Executed: GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE TO homeworku;');
  DBMS_OUTPUT.PUT_LINE('[A6] Note: CREATE SEQUENCE is required by Oracle to create IDENTITY columns (internal sequence).');
  DBMS_OUTPUT.PUT_LINE('[A6] Done - these are the only system privileges granted directly to HOMEWORKU.');
END;
/

-- Proof 1: DBA_USERS (default ts, temp ts, profile, status)
SELECT username, default_tablespace, temporary_tablespace, profile, account_status
FROM   dba_users
WHERE  username = 'HOMEWORKU';

-- Proof 2: DBA_TS_QUOTAS (HOMEWORKTS, max_bytes = 104857600 = 100 MB)
SELECT tablespace_name, bytes, ROUND(bytes / 1048576, 2) AS used_mb,
       max_bytes, ROUND(max_bytes / 1048576, 2) AS quota_mb, blocks, max_blocks
FROM   dba_ts_quotas
WHERE  username = 'HOMEWORKU'
ORDER  BY tablespace_name;

-- Proof 3: system privileges, roles, object grants
SELECT privilege, admin_option FROM dba_sys_privs WHERE grantee = 'HOMEWORKU' ORDER BY privilege;
SELECT granted_role, admin_option FROM dba_role_privs WHERE grantee = 'HOMEWORKU' ORDER BY granted_role;
SELECT owner, table_name, privilege FROM dba_tab_privs WHERE grantee = 'HOMEWORKU' ORDER BY owner, table_name, privilege;
```

**المخرجات:**
- `outputs/01_osama/A6_user_properties.txt`: `HOMEWORKU — DEFAULT_TABLESPACE = HOMEWORKTS — TEMPORARY_TABLESPACE = HOMEWORKTEMP — PROFILE = HOMEWORKPF — ACCOUNT_STATUS = OPEN`.
- `outputs/01_osama/A6_user_quota.txt`: `HOMEWORKTS — BYTES = 0 — MAX_BYTES = 104857600 (100.00 MB) — MAX_BLOCKS = 12800`.
- `outputs/01_osama/A6_user_privs.txt` (لقطة وقت تنفيذ A6 — الخطوة 1): صلاحيات النظام ثلاث فقط: `CREATE SEQUENCE`، `CREATE SESSION`، `CREATE TABLE` (كلها `ADMIN_OPTION = NO`)؛ الأدوار: لا شيء؛ الصلاحيات على كائنات الآخرين: لا شيء. (الصلاحيات التي أُضيفت لاحقاً لتشغيل الجزء الثاني موضحة في الملاحظات أدناه وفي `outputs/01_osama/A6_part2_grants.txt`.)
- `outputs/01_osama/A6_connect_test.txt`: اتصال فعلي باسم `homeworku/Homework2026@//localhost:1521/FREEPDB1` من داخل الحاوية (ومن Windows عبر المنفذ 1522): `CONNECTED_USER = HOMEWORKU`، `SERVICE_NAME = freepdb1`، وقائمة الجداول العشرة تظهر لأن المستخدم هو مالك المخطط.

**ملاحظات/قرارات تصميمية:**
- **الانحراف الوحيد عن نص السؤال:** إضافة `CREATE SEQUENCE` إلى الصلاحيات الممنوحة، وهي ضرورة تقنية لأعمدة `IDENTITY` في المخطط (القرار D7)؛ بدونها لا يمكن تنفيذ A10 أصلاً. الصلاحيات لا تزال «الحد الأدنى الممكن»: لا شيء غير الاتصال وإنشاء الجداول وإنشاء التسلسلات الضرورية لتلك الجداول.
- كلمة المرور `Homework2026` هي كلمة مرور المشروع الاتفاقية (غير سرية). بعد هذه الخطوة (وقت لقطة A6) تُمنح `homeworku` لاحقاً الصلاحيات التي تتطلبها المهام التالية، وتُوثَّق كلٌّ في موضعها:
  - في **A7** (محمد): دور `HOMEWORK_ROLE` (`CREATE SESSION` + `SELECT, INSERT, UPDATE, DELETE` على `homework_other.branch_targets`) — ولا يتضمن `CREATE INDEX` لأنها ليست صلاحية نظام في Oracle أصلاً؛ مالك الجدول ينشئ الفهارس على جداوله مباشرة (وقد وثّق محمد ذلك في قسمه).
  - **A9**: `READ, WRITE ON DIRECTORY homework_backup_dir` لتنفيذ التصدير المنطقي.
  - **B11**: `EXECUTE ON SYS.DBMS_LOCK` لاستخدام `DBMS_LOCK.SLEEP` في تجربة الجمود.
  - **تجميع الجزء الثاني (G6):** `CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW` عبر السكربت `sql/01_osama/01b_part2_grants.sql` (مخرجه `outputs/01_osama/A6_part2_grants.txt`، وفيه تظهر الصلاحيات المباشرة بعد المنح: 6 صلاحيات نظام).
- لذلك فإن `A6_user_privs.txt` لقطة تاريخية للحالة عند تنفيذ A6؛ وعند إعادة البناء النهائي تُلتقط بعد المرحلة 1 وقبل منح صلاحيات الجزء الثاني (انظر `sql/00_INSTALL_RUNBOOK.md`). لا تمنح هذه الخطوة أي صلاحية إدارية (`DBA`، `RESOURCE`، `UNLIMITED TABLESPACE`، `CREATE ANY ...`).

---

## A10 — بناء بنية المعطيات (المخطط) داخل مخطط `homeworku`

**السؤال الأصلي:**
> بناء بنية المعطيات المطلوبة ضمن الـ schema الخاصة بالمستخدم السابق.

**المطلوب:** إنشاء الجداول العشرة مع المفاتيح والقيود كما في مخطط ERD داخل مخطط `HOMEWORKU`.

**الشرح:**
- يُنفَّذ السكربت `sql/01_osama/02_schema.sql` باسم `homeworku` (صلاحية `CREATE TABLE` + الحصة 100M + `CREATE SEQUENCE` لأعمدة الهوية).
- في بداية السكربت **بلوك تنظيف محمي** (Guarded cleanup) يفحص `USER_VIEWS` و`USER_TABLES` ويحذف — إن وُجدت — العرض `V_CUSTOMER_LOAN_PAYMENTS` أولاً، ثم الجدول `AUDIT_LOG`، ثم الجداول العشرة بترتيب عكسي مع `CASCADE CONSTRAINTS PURGE`؛ بذلك يكون السكربت خطوة «إعادة تهيئة المخطط» الآمنة والقابلة للتكرار في أي وقت (حتى بعد تركيب وحدات PL/SQL والمشغلات لاحقاً)، ولا يفشل على مخطط فارغ.
- ثم تُنشأ الجداول العشرة بترتيب يحترم اعتماديات المفاتيح الأجنبية:

| # | الجدول | المفتاح الأساسي | أهم القيود |
|---|---|---|---|
| 1 | `BRANCH` | `Branch_ID` (IDENTITY) | `UQ_BRANCH_CODE` |
| 2 | `EMPLOYEE` | `Employee_ID` (IDENTITY) | `FK_EMPLOYEE_BRANCH` |
| 3 | `CUSTOMER` | `Customer_ID` (IDENTITY) | `UQ_CUSTOMER_EMAIL` |
| 4 | `EXTERNAL_CUSTOMER` | `ECustomer_ID` (IDENTITY) | — |
| 5 | `ACCOUNT` | `Account_ID` (IDENTITY) | `UQ_ACCOUNT_NUMBER`، `FK_ACCOUNT_BRANCH`، `CK_ACCOUNT_TYPE`، `CK_ACCOUNT_BALANCE` |
| 6 | `CUSTOMER_ACCOUNT` | مركّب (`Customer_ID`, `Account_ID`) | `FK_CA_CUSTOMER`، `FK_CA_ACCOUNT`، `CK_CA_SHARE` |
| 7 | `CARD` | `Card_ID` (IDENTITY) | `UQ_CARD_NUMBER`، `FK_CARD_ACCOUNT`، `FK_CARD_CUSTOMER`، `CK_CARD_TYPE`، `CK_CARD_STATUS`، `CK_CARD_NUMBER`، `CK_CARD_CVV` |
| 8 | `LOAN` | `Loan_ID` (IDENTITY) | `FK_LOAN_CUSTOMER`، `CK_LOAN_AMOUNT`، `CK_LOAN_RATE`، `CK_LOAN_TERM`، `CK_LOAN_STATUS` |
| 9 | `LOAN_PAYMENT` | `Payment_ID` (IDENTITY) | `FK_LP_LOAN`، `FK_LP_CUSTOMER`، `FK_LP_ACCOUNT`، `CK_LP_AMOUNT`، `CK_LP_REMAINING`، `CK_LP_STATUS`، `CK_LP_LATE_FEE` |
| 10 | `TRANSACTION` | `Transaction_ID` (IDENTITY) | `CK_TXN_TYPE`، `CK_TXN_AMOUNT`، `CK_TXN_ACCOUNTS`، `FK_TXN_SENDER`، `FK_TXN_RECEIVER`، `FK_TXN_ECUST`، `FK_TXN_CARD`، `FK_TXN_EMPLOYEE` |

- **أعمدة الهوية:** كل جدول له مفتاح أساسي بديل (surrogate) يحمل `NUMBER GENERATED BY DEFAULT ON NULL AS IDENTITY (START WITH 1000)`، أي **9 أعمدة هوية** (جدول `CUSTOMER_ACCOUNT` له مفتاح أساسي مركّب من مفتاحين أجنبيين ولا عمود هوية فيه). الفكرة من `START WITH 1000`: البيانات التجريبية تستخدم معرّفات صريحة أقل من 1000، فتبدأ المعرّفات المُولَّدة وقت التشغيل من 1000 ولا تتصادم مع البيانات التجريبية أبداً.
- **قاموس البيانات:** أُضيف `COMMENT ON TABLE` لكل الجداول العشرة و`COMMENT ON COLUMN` لكل الأعمدة (67 عموداً) — أي 77 تعليقاً إنجليزياً قصيراً تظهر في التقرير كقاموس بيانات.
- **قاعدة المشرفة (D15):** «لكل عميل حساب واحد على الأقل» قاعدة على مستوى **البيانات** لا المخطط؛ لا يوجد قيد إضافي في DDL، وتُطبَّق في بيانات البذور (العميل 6 يملك الحساب 111) ويتحقق منها بلوك التحقق في سكربت البذور.

**الكود (`sql/01_osama/02_schema.sql` — بلوك التنظيف ثم DDL الكامل):**

```sql
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

-- Guarded cleanup: drop, only if present, the view, AUDIT_LOG and the 10 tables
-- (CASCADE CONSTRAINTS also drops their triggers, indexes and FKs).
DECLARE
  TYPE t_name_tab IS TABLE OF VARCHAR2(30);
  v_views  t_name_tab := t_name_tab('V_CUSTOMER_LOAN_PAYMENTS');
  v_tables t_name_tab := t_name_tab('TRANSACTION', 'LOAN_PAYMENT', 'CARD', 'LOAN',
                                    'CUSTOMER_ACCOUNT', 'ACCOUNT', 'EXTERNAL_CUSTOMER',
                                    'EMPLOYEE', 'CUSTOMER', 'BRANCH');
  v_n      NUMBER;
  v_dropped NUMBER := 0;
BEGIN
  FOR i IN 1 .. v_views.COUNT LOOP
    SELECT COUNT(*) INTO v_n FROM user_views WHERE view_name = v_views(i);
    IF v_n > 0 THEN
      EXECUTE IMMEDIATE 'DROP VIEW ' || v_views(i);
      DBMS_OUTPUT.PUT_LINE('Dropped view  ' || v_views(i));
      v_dropped := v_dropped + 1;
    END IF;
  END LOOP;

  SELECT COUNT(*) INTO v_n FROM user_tables WHERE table_name = 'AUDIT_LOG';
  IF v_n > 0 THEN
    EXECUTE IMMEDIATE 'DROP TABLE AUDIT_LOG CASCADE CONSTRAINTS PURGE';
    DBMS_OUTPUT.PUT_LINE('Dropped table AUDIT_LOG');
    v_dropped := v_dropped + 1;
  END IF;

  FOR i IN 1 .. v_tables.COUNT LOOP
    SELECT COUNT(*) INTO v_n FROM user_tables WHERE table_name = v_tables(i);
    IF v_n > 0 THEN
      EXECUTE IMMEDIATE 'DROP TABLE ' || v_tables(i) || ' CASCADE CONSTRAINTS PURGE';
      DBMS_OUTPUT.PUT_LINE('Dropped table ' || v_tables(i));
      v_dropped := v_dropped + 1;
    END IF;
  END LOOP;

  IF v_dropped = 0 THEN
    DBMS_OUTPUT.PUT_LINE('Cleanup: no previous schema objects found (fresh schema).');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Cleanup complete: ' || v_dropped || ' object(s) dropped.');
  END IF;
END;
/

-- A10 - Schema DDL (canonical contract, 00-PROJECT-OVERVIEW.md section 6.4)
-- Creation order matters (FK dependencies).

CREATE TABLE BRANCH (
  Branch_ID    NUMBER GENERATED BY DEFAULT ON NULL AS IDENTITY (START WITH 1000) CONSTRAINT PK_BRANCH PRIMARY KEY,
  Branch_Code  VARCHAR2(20)  NOT NULL CONSTRAINT UQ_BRANCH_CODE UNIQUE,
  Address      VARCHAR2(200) NOT NULL,
  Phone        VARCHAR2(20)
);

CREATE TABLE EMPLOYEE (
  Employee_ID  NUMBER GENERATED BY DEFAULT ON NULL AS IDENTITY (START WITH 1000) CONSTRAINT PK_EMPLOYEE PRIMARY KEY,
  First_Name   VARCHAR2(50) NOT NULL,
  Last_Name    VARCHAR2(50) NOT NULL,
  Position     VARCHAR2(50) NOT NULL,
  Branch_ID    NUMBER NOT NULL CONSTRAINT FK_EMPLOYEE_BRANCH REFERENCES BRANCH (Branch_ID)
);

CREATE TABLE CUSTOMER (
  Customer_ID   NUMBER GENERATED BY DEFAULT ON NULL AS IDENTITY (START WITH 1000) CONSTRAINT PK_CUSTOMER PRIMARY KEY,
  First_Name    VARCHAR2(50) NOT NULL,
  Last_Name     VARCHAR2(50) NOT NULL,
  Date_of_Birth DATE NOT NULL,
  Address       VARCHAR2(200),
  Phone         VARCHAR2(20),
  Email         VARCHAR2(100) CONSTRAINT UQ_CUSTOMER_EMAIL UNIQUE
);

CREATE TABLE EXTERNAL_CUSTOMER (
  ECustomer_ID   NUMBER GENERATED BY DEFAULT ON NULL AS IDENTITY (START WITH 1000) CONSTRAINT PK_EXT_CUSTOMER PRIMARY KEY,
  First_Name     VARCHAR2(50)  NOT NULL,
  Last_Name      VARCHAR2(50)  NOT NULL,
  Bank_Name      VARCHAR2(100) NOT NULL,
  IBAN_Number    VARCHAR2(34)  NOT NULL,
  Account_Number VARCHAR2(30)  NOT NULL
);

CREATE TABLE ACCOUNT (
  Account_ID     NUMBER GENERATED BY DEFAULT ON NULL AS IDENTITY (START WITH 1000) CONSTRAINT PK_ACCOUNT PRIMARY KEY,
  Account_Number VARCHAR2(20) NOT NULL CONSTRAINT UQ_ACCOUNT_NUMBER UNIQUE,
  Account_Type   VARCHAR2(10) NOT NULL,
  Balance        NUMBER(15,2) DEFAULT 0 NOT NULL,
  Opening_Date   DATE DEFAULT SYSDATE NOT NULL,
  Branch_ID      NUMBER NOT NULL CONSTRAINT FK_ACCOUNT_BRANCH REFERENCES BRANCH (Branch_ID),
  CONSTRAINT CK_ACCOUNT_TYPE    CHECK (Account_Type IN ('CHECKING','SAVINGS','BUSINESS')),
  CONSTRAINT CK_ACCOUNT_BALANCE CHECK (Balance >= 0)
);

CREATE TABLE CUSTOMER_ACCOUNT (
  Customer_ID     NUMBER NOT NULL CONSTRAINT FK_CA_CUSTOMER REFERENCES CUSTOMER (Customer_ID),
  Account_ID      NUMBER NOT NULL CONSTRAINT FK_CA_ACCOUNT  REFERENCES ACCOUNT (Account_ID),
  Ownership_Share NUMBER(5,2) DEFAULT 1 NOT NULL,
  CONSTRAINT PK_CUSTOMER_ACCOUNT PRIMARY KEY (Customer_ID, Account_ID),
  CONSTRAINT CK_CA_SHARE CHECK (Ownership_Share > 0 AND Ownership_Share <= 1)
);

CREATE TABLE CARD (
  Card_ID         NUMBER GENERATED BY DEFAULT ON NULL AS IDENTITY (START WITH 1000) CONSTRAINT PK_CARD PRIMARY KEY,
  Card_Number     VARCHAR2(16) NOT NULL CONSTRAINT UQ_CARD_NUMBER UNIQUE,
  Card_Type       VARCHAR2(10) NOT NULL,
  Expiration_Date DATE NOT NULL,
  CVV_Code        VARCHAR2(3) NOT NULL,
  Issue_Date      DATE DEFAULT SYSDATE NOT NULL,
  Card_Status     VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL,
  Account_ID      NUMBER NOT NULL CONSTRAINT FK_CARD_ACCOUNT  REFERENCES ACCOUNT (Account_ID),
  Customer_ID     NUMBER NOT NULL CONSTRAINT FK_CARD_CUSTOMER REFERENCES CUSTOMER (Customer_ID),
  CONSTRAINT CK_CARD_TYPE   CHECK (Card_Type IN ('DEBIT','CREDIT','PREPAID')),
  CONSTRAINT CK_CARD_STATUS CHECK (Card_Status IN ('ACTIVE','BLOCKED','EXPIRED','INACTIVE')),
  CONSTRAINT CK_CARD_NUMBER CHECK (REGEXP_LIKE (Card_Number, '^[0-9]{16}$')),
  CONSTRAINT CK_CARD_CVV    CHECK (REGEXP_LIKE (CVV_Code, '^[0-9]{3}$'))
);

CREATE TABLE LOAN (
  Loan_ID          NUMBER GENERATED BY DEFAULT ON NULL AS IDENTITY (START WITH 1000) CONSTRAINT PK_LOAN PRIMARY KEY,
  Loan_Amount      NUMBER(15,2) NOT NULL,
  Interest_Rate    NUMBER(5,2)  NOT NULL,
  Term             NUMBER(4)    NOT NULL,
  Application_Date DATE DEFAULT SYSDATE NOT NULL,
  Approval_Status  VARCHAR2(10) DEFAULT 'PENDING' NOT NULL,
  Customer_ID      NUMBER NOT NULL CONSTRAINT FK_LOAN_CUSTOMER REFERENCES CUSTOMER (Customer_ID),
  CONSTRAINT CK_LOAN_AMOUNT CHECK (Loan_Amount > 0),
  CONSTRAINT CK_LOAN_RATE   CHECK (Interest_Rate BETWEEN 0 AND 100),
  CONSTRAINT CK_LOAN_TERM   CHECK (Term > 0),
  CONSTRAINT CK_LOAN_STATUS CHECK (Approval_Status IN ('PENDING','APPROVED','REJECTED'))
);

CREATE TABLE LOAN_PAYMENT (
  Payment_ID          NUMBER GENERATED BY DEFAULT ON NULL AS IDENTITY (START WITH 1000) CONSTRAINT PK_LOAN_PAYMENT PRIMARY KEY,
  Loan_ID             NUMBER NOT NULL CONSTRAINT FK_LP_LOAN     REFERENCES LOAN (Loan_ID),
  Customer_ID         NUMBER NOT NULL CONSTRAINT FK_LP_CUSTOMER REFERENCES CUSTOMER (Customer_ID),
  Account_ID          NUMBER NOT NULL CONSTRAINT FK_LP_ACCOUNT  REFERENCES ACCOUNT (Account_ID),
  Payment_Date        DATE DEFAULT SYSDATE NOT NULL,
  Payment_Amount      NUMBER(15,2) NOT NULL,
  Remaining_Balance   NUMBER(15,2) NOT NULL,
  Payment_Status      VARCHAR2(10) NOT NULL,
  Late_Fee            NUMBER(15,2),
  Account_Cut_Off_Date DATE NOT NULL,
  CONSTRAINT CK_LP_AMOUNT    CHECK (Payment_Amount > 0),
  CONSTRAINT CK_LP_REMAINING CHECK (Remaining_Balance >= 0),
  CONSTRAINT CK_LP_STATUS    CHECK (Payment_Status IN ('PAID','PARTIAL','OVERDUE')),
  CONSTRAINT CK_LP_LATE_FEE  CHECK (Late_Fee >= 0)
);

CREATE TABLE TRANSACTION (
  Transaction_ID      NUMBER GENERATED BY DEFAULT ON NULL AS IDENTITY (START WITH 1000) CONSTRAINT PK_TRANSACTION PRIMARY KEY,
  Transaction_Date    TIMESTAMP(6) DEFAULT SYSTIMESTAMP NOT NULL,
  Transaction_Type    VARCHAR2(10) NOT NULL,
  Amount              NUMBER(15,2) NOT NULL,
  Description         VARCHAR2(200),
  Sender_Account_ID   NUMBER,
  Receiver_Account_ID NUMBER,
  ECustomer_ID        NUMBER,
  Card_ID             NUMBER,
  Employee_ID         NUMBER,
  CONSTRAINT CK_TXN_TYPE   CHECK (Transaction_Type IN ('WITHDRAWAL','TRANSFER','DEPOSIT')),
  CONSTRAINT CK_TXN_AMOUNT CHECK (Amount > 0),
  CONSTRAINT CK_TXN_ACCOUNTS CHECK (
        (Transaction_Type = 'DEPOSIT'    AND Receiver_Account_ID IS NOT NULL AND Sender_Account_ID IS NULL)
     OR (Transaction_Type = 'WITHDRAWAL' AND Sender_Account_ID IS NOT NULL AND Receiver_Account_ID IS NULL)
     OR (Transaction_Type = 'TRANSFER'   AND Sender_Account_ID IS NOT NULL AND Receiver_Account_ID IS NOT NULL
                                          AND Sender_Account_ID <> Receiver_Account_ID)),
  CONSTRAINT FK_TXN_SENDER   FOREIGN KEY (Sender_Account_ID)   REFERENCES ACCOUNT (Account_ID),
  CONSTRAINT FK_TXN_RECEIVER FOREIGN KEY (Receiver_Account_ID) REFERENCES ACCOUNT (Account_ID),
  CONSTRAINT FK_TXN_ECUST    FOREIGN KEY (ECustomer_ID)        REFERENCES EXTERNAL_CUSTOMER (ECustomer_ID),
  CONSTRAINT FK_TXN_CARD     FOREIGN KEY (Card_ID)             REFERENCES CARD (Card_ID),
  CONSTRAINT FK_TXN_EMPLOYEE FOREIGN KEY (Employee_ID)         REFERENCES EMPLOYEE (Employee_ID)
);

-- Data dictionary: 10 COMMENT ON TABLE + 67 COMMENT ON COLUMN statements follow
-- in the file (examples):
COMMENT ON TABLE  BRANCH            IS 'Bank branches';
COMMENT ON COLUMN ACCOUNT.Balance   IS 'Current account balance (must be >= 0)';
COMMENT ON COLUMN CUSTOMER_ACCOUNT.Ownership_Share IS 'Decimal fraction of ownership: 0 < share <= 1 (1.00 = 100%)';
```

> عبارات `COMMENT ON TABLE/COLUMN` السبعة والسبعون كاملةً موجودة في `sql/01_osama/02_schema.sql` وتُدرج كاملة في ملحق الكود من التقرير النهائي.

**التحقق: `sql/01_osama/test_schema.sql` (يُنفَّذ باسم `homeworku`):**
- يتحقق من وجود الجداول العشرة وأعداد أعمدتها (67 عموداً)، ووجود 10 تعليقات جداول و67 تعليق أعمدة.
- يلخّص القيود من `USER_CONSTRAINTS`: **P = 10** مفاتيح أساسية، **U = 4** قيود تفرد، **R = 15** مفاتيح أجنبية، **C = 74** (منها **18** قيد CHECK مسمّى + **56** قيد NOT NULL تلقائياً من Oracle)؛ القيود المسمّاة (PK/UQ/FK/CK) = **47** قيداً.
- يعرض أعمدة الهوية من `USER_TAB_IDENTITY_COLS`: **9** أعمدة، جميعها `GENERATION_TYPE = BY DEFAULT` و`START WITH: 1000` و`INCREMENT BY: 1`.
- **اختبارات السلوك (16 اختباراً):** تُدخل صفوفاً تمهيدية (فرع، عميل، حسابان) ثم ينفَّذ كل اختبار داخل `SAVEPOINT` ويُلغى بـ `ROLLBACK TO`، وفي النهاية `ROLLBACK` شامل فلا يبقى أي أثر في المخطط:
  - **13 حالة سلبية مرفوضة:** نوع عملية خاطئ `BOGUS`، رصيد سالب `-5`، نوع حساب خاطئ `CRYPTO`، رقم حساب مكرر، تحويل من الحساب إلى نفسه، إيداع مع حساب مُرسِل، سحب بدون حساب مُرسِل، مبلغ صفر، حذف فرع مرتبط بحساب (FK)، رقم بطاقة ليس 16 رقماً، CVV ليس 3 أرقام، نسبة ملكية = 0، حالة قرض خاطئة `MAYBE`.
  - **3 حالات إيجابية مقبولة:** إيداع صحيح، تحويل صحيح 101→102، بطاقة صحيحة.
- `USER_TAB_IDENTITY_COLS` يُظهر أسماء التسلسلات الداخلية (`ISEQ$$_...`) المتغيرة بحسب وقت الإنشاء — طبيعي.

**المخرجات:**
- `outputs/01_osama/A10_tables_list.txt`: الجداول العشرة `OK` مع أعداد الأعمدة (6، 4، 9، 7، 3، 5، 6، 7، 10، 10)؛ الملخص `EXPECTED_TABLES = 10`، `TABLES_FOUND = 10`؛ التعليقات `TABLE_COMMENTS = 10`، `COLUMN_COMMENTS = 67`.
- `outputs/01_osama/A10_constraints_summary.txt`: جدولان — التوزيع حسب النوع (C=74, P=10, R=15, U=4) وقائمة القيود المسمّاة الـ 47 مرتبة حسب الجدول والنوع، ثم ملخص المسمّاة (C=18, P=10, R=15, U=4).
- `outputs/01_osama/A10_identity_columns.txt`: الأعمدة التسعة مع `START WITH: 1000` و`INCREMENT BY: 1`، والتحقق `IDENTITY_COLUMNS = 9`، `START_AT_1000 = 9`.
- `outputs/01_osama/A10_constraint_tests.txt`: كل الاختبارات `PASS` والنتيجة النهائية `RESULT: ALL TESTS PASSED (fixture rolled back, schema unchanged)`.

**ملاحظات/قرارات تصميمية:**
- **9 أعمدة هوية وليس 10:** جدول `CUSTOMER_ACCOUNT` مفتاحه الأساسي مركّب (`Customer_ID`, `Account_ID`) ولا يحمل عمود هوية؛ الجداول التسعة الأخرى لكل منها عمود هوية واحد (وهذا مطابق تماماً للـ DDL القانوني في §6.4).
- **قيد `CK_TXN_ACCOUNTS` (القرار D3):** جعل `Sender_Account_ID` قابلاً للـ NULL لأن الإيداع لا مُرسِل له، والقيد يفرض «شكلاً واحداً صحيحاً» لكل نوع: `DEPOSIT` (مستلم فقط، مُرسِل NULL)، `WITHDRAWAL` (مُرسِل فقط، مستلم NULL — وتشمل سحب البطاقة والسحب إلى عميل خارجي عبر `Card_ID`/`ECustomer_ID`)، `TRANSFER` (الاثنان معاً ومختلفان).
- **`TRANSACTION` ليس كلمة محجوزة** في Oracle، لذلك أُنشئ بدون علامات اقتباس (لو اقتبس لصار اسمه بحساسية حالة أحرف وأوجب اقتباسه في كل استعلام).
- **قيد النطاق `CK_CA_SHARE` (القرار D1):** `Ownership_Share` كسر عشري `0 < share ≤ 1` (1.00 = 100%).
- **اختبار النوع الخاطئ `BOGUS`:** الصف يخالف `CK_TXN_TYPE` ويخالف بالضرورة `CK_TXN_ACCOUNTS` أيضاً (لأن أشكال الحسابات الثلاثة لا تشمل نوعاً غير معروف)؛ Oracle يفحص القيود بترتيب غير مضمون، وقد أبلغ في تشغيلنا عن `CK_TXN_ACCOUNTS` أولاً. الاختبار يعتبر النتيجة «مرفوض بقيد على TRANSACTION» (`CK_TXN_`) — والصف مرفوض في كل الأحوال. لاحظ في `A10_constraints_summary.txt` أن `CK_TXN_TYPE` موجود ونافذ.
- **بيانات الاختبار لا تُترك في المخطط:** سكربت التحقق يعمل كاملاً داخل معاملة واحدة تنتهي بـ `ROLLBACK`، لذلك يبقى المخطط فارغاً بعد `test_schema.sql` وجاهزاً لسكربت البذور (الخطوة 2).
- عند إعادة تشغيل `02_schema.sql` بعد تركيب المشغلات والعرض لاحقاً: يحذف البلوك العرض أولاً ثم `AUDIT_LOG` ثم الجداول العشرة مع مشغلاتها وفهارسها (`CASCADE CONSTRAINTS`)، وقد جُرِّب ذلك فعلياً على قاعدة الاختبار.

---

## ملخص القرارات والملاحظات الخاصة بهذا القسم

1. **البيئة:** Oracle Database 23ai Free (23.9) داخل Docker، الحاوية `oracle-bank`، الحجم الدائم `oracle-bank-data`، الـ PDB `FREEPDB1`، منفذ المضيف 1522 (لأن 1521 مشغول بـ Oracle XE على الجهاز)، وضع `ARCHIVELOG` مفعّل، `RESOURCE_LIMIT=TRUE`.
2. **تثبيت الوسم `23.9-slim`:** لأن `23-slim/latest` الحالي هو Oracle 26ai وليس 23ai.
3. **`CREATE SMALLFILE TABLESPACE`** في A1: لأن الافتراضي في 23ai هو bigfile الذي يرفض ثلاثة ملفات (`ORA-32774`).
4. **`CREATE SEQUENCE` ضمن صلاحيات `homeworku` وقت A6:** ضرورة تقنية لأعمدة `IDENTITY` (بدونها `ORA-01031` عند إنشاء أول جدول). لاحقاً تُضاف فقط الصلاحيات التي تتطلبها مهام الجزء الثاني: `CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW` (سكربت التكامل `01b_part2_grants.sql`)، و`EXECUTE ON DBMS_LOCK` (B11)، و`READ, WRITE` على دليل النسخ الاحتياطي (A9)، ودور `HOMEWORK_ROLE` للقراءة والـ DML على جدول المخطط الآخر (A7) — مع بقاء المبدأ: الحد الأدنى من الصلاحيات، دون أي صلاحية إدارية (`DBA`/`RESOURCE`/`UNLIMITED TABLESPACE`/`CREATE ANY`). ملف `A6_user_privs.txt` لقطة للحظة A6؛ والتفاصيل في `A6_part2_grants.txt` وأقسام A7/A9.
5. **`PASSWORD_GRACE_TIME 0`** في A5 ليتم «التغيير كل 30 يوماً» بدقة.
6. **قاعدة المشرفة D15** («لكل عميل حساب واحد على الأقل») قاعدة بيانات لا DDL؛ تُطبَّق في سكربت البذور (الخطوة 2) مع فحص «عملاء بلا حساب = 0 صفوف».
7. **إعادة التشغيل الآمنة:** `01_environment.sql` و`02_schema.sql` و`test_schema.sql` جميعها قابلة لإعادة التشغيل دون أخطاء ولا آثار جانبية، وجُرِّبت إعادة تشغيلها فعلياً.
