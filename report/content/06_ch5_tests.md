# الفصل الخامس — الاختبارات والتحقق ودليل إعادة البناء

عُرضت في الفصول السابقة نتائج كل مهمة مع مخرجاتها. يجمع هذا الفصل الصورة الكلية: ملخص جميع الاختبارات التي نُفِّذت على قاعدة البيانات الحية ({{REF:tbl-tests}})، ثم جدول الأرقام المرجعية المتقاطعة التي تُستخدم للتحقق من الاتساق بين المهام ({{REF:tbl-ref}})، ثم دليل إعادة البناء النظيف من الصفر بالترتيب الذي تم التحقق منه فعلياً في المرحلة النهائية G6. كل الاختبارات التي تُعدّل البيانات تعمل داخل معاملات أو نقاط حفظ (Savepoints) وتنتهي بـ `ROLLBACK`، باستثناء تجربة B7 التي تُثبِّت التحويل 15,000 عمداً لتوليد صف التدقيق المطلوب (فتصبح الأرصدة النهائية 101=10000 و102=23000)، ولذلك لا يُعاد تشغيل `12_audit_tests.sql` دون إعادة تهيئة المخطط.

## 5.1 ملخص نتائج الاختبارات

{{TCAP:tbl-tests|ملخص جميع الاختبارات المنفَّذة على قاعدة البيانات الحية: المهمة، ما اختبر، النتيجة الفعلية، والمخرج المرجعي.}}
| المهمة | ما تم اختباره | النتيجة الفعلية المختصرة | المخرج المرجعي |
|---|---|---|---|
| **A1** | إنشاء `HOMEWORKTS` من ثلاثة ملفات والتحقق من القاموس | 3 ملفات (400+300+300 = 1000 MB)، تمدد 10M وحد أقصى 2000M، الحالة `ONLINE` | `A1_tablespace_created.txt` |
| **A2** | `SHUTDOWN` ثم `STARTUP MOUNT` وفحص ملفات التحكم ثم إعادة الفتح | 2 ملف تحكم، `SEQUENCE# 1372`، 43 قسماً، فشل `ORA-12514` ثم `FREE/FREEPDB1 READ WRITE` | `A2_controlfile_mount.txt` |
| **A3** | استعلامات مكونات الذاكرة الخمسة | SGA Target 1536، buffer cache 832، PGA 512، shared pool 448، Java 128، Shared IO 80، large pool 16 (MB) | `A3_*.txt` |
| **A4** | إنشاء `HOMEWORKTEMP` 200 MB وجعلها الافتراضية | ملف مؤقت 200 MB، `DEFAULT_TEMP_TABLESPACE = HOMEWORKTEMP` | `A4_temp_default.txt` |
| **A5** | قيود `HOMEWORKPF` وإثبات القفل بعد 3 محاولات | 18 صفاً بالقيم المطلوبة، `resource_limit = TRUE`، `HW_TEST` ← `LOCKED(TIMED)` ثم `ORA-28000` | `A5_profile_limits.txt`، `A5_lockout_proof.txt` |
| **A6** | إنشاء `homeworku` والحصة والصلاحيات واختبار الاتصال | 100 MB حصة، 3 صلاحيات مباشرة (ثم 6 بعد 01b)، اتصال ناجح، 10 جداول ظاهرة | `A6_*.txt`، `A6_part2_grants.txt` |
| **A7** | الدور `HOMEWORK_ROLE`: 4 اختبارات إيجابية و4 سلبية (مع `SET ROLE`) | الإيجابية ناجحة؛ السلبية: `ORA-00942`، `ORA-01031`، `ORA-41900`، ثم عودة الوصول بعد إعادة تمكين الدور | `A7_role_*.txt` |
| **A8** | `ALTER SYSTEM SWITCH LOGFILE` ومقارنة الحالة قبل/بعد | `CURRENT`: Group 2 (SEQ 18) ← Group 1 (SEQ 19)، وأرشيف 13–17 | `A8_redo_before_after.txt` |
| **A9** | فحص ARCHIVELOG والمقاطع والدليل، ثم Data Pump كامل بالسجل | 0 مقاطع خارج `HOMEWORKTS`، المهمة `SYS_EXPORT_SCHEMA_01` مكتملة (11 جدولاً + PL/SQL، 1,183,744 بايت، 44 ثانية)؛ RMAN جاهز وقيد الصورة موثّق | `A9_log_mode.txt`، `A9_segments_by_tablespace.txt`، `A9_datapump_export.log` |
| **A10** | الجداول والقيود والهويات و16 اختبار سلوك | 10 جداول/67 عموداً/77 تعليقاً؛ P10 U4 R15 C74؛ 47 قيداً مسمّى؛ 9 هويات من 1000؛ 16/16 PASS | `A10_*.txt` |
| **Seed** | أعداد الصفوف والنسب وD15 والأرصدة المرجعية | 3/5/6/3/11/13/6/5/12/15؛ مجموع النسب 1.00؛ 0 عملاء بلا حساب؛ الإجمالي 108,200 | `seed_verification.txt` |
| **B1** | `F_CUSTOMER_NET_BALANCE` على البذرة + العميل 9999 | 23000 / −2600 / 23500 / 17700 / 7600 / 5000؛ `ORA-20001` | `B1_net_balance.txt` |
| **B2** | تحويل 500 (101→102) ثم 7 حالات رفض | 24500/8500 ثم `ROLLBACK`؛ `-20010`… `-20014`؛ `CK_ACCOUNT_BALANCE` يمنع الرصيد السالب | `B2_transfer_tests.txt` |
| **B3** | دفع 120 بالبطاقة 1 ثم 7 حالات رفض | 101: 25000 ← 24880 ثم `ROLLBACK`؛ `-20015`… `-20019` و`-20013` و`-20010` | `B3_card_tests.txt` |
| **B4** | دفعات 500 ثم 300+15 ثم 7200 وحالات الرفض `-20020`… `-20026` | 1016/1017/1020؛ المتبقي 7500/7200/0؛ الحالات PARTIAL/OVERDUE/PAID؛ الحساب 24500/24200/17000؛ ثم `ROLLBACK` | `B4_loan_payment_tests.txt` |
| **B5** | إدخال دفعتين 1000 عبر المنظور وحالات الرفض | 1027 (15000) ثم 1028 (14000)؛ الحساب 102: 8000 ← 7000 ← 6000 (خصم مرة واحدة)؛ `-20021/-20022/-20024`؛ ثم `ROLLBACK` | `B5_view_tests.txt` |
| **B6** | إنشاء `AUDIT_LOG` و10 قوادح ثم مثال الحساب ومسار العمل | 10 قوادح `ENABLED`؛ صفوف 1–3 للحساب 1000؛ صفوف 4–8 لمسار التحويل والدفعة ثم تراجعت بـ `ROLLBACK` | `B6_compile.txt`، `B6_account_demo.txt`، `B6_business_flow.txt` |
| **B7** | تحويل 15000 مثبَّت ثم استعلام الزيادة > 10,000 | صف واحد `Audit_ID=10` (102: 8000 ← 23000، +15000)؛ الأرصدة 101=10000 و102=23000 | `B7_query.txt` |
| **B8** | تعددية 11 عموداً + عرض Bitmap مؤقت | 7 مرشحين و4 غير مرشحين؛ الخطة الافتراضية FULL SCAN (Cost 3) والمجبَرة BITMAP (Cost 5)؛ النتيجة 4؛ الفهرس التجريبي محذوف | `B8_cardinalities.txt`، `B8_bitmap_demo_plan.txt` |
| **B9** | خطة الاستعلام اليومي قبل/بعد `IX_LOAN_PAYMENT_CUST_DATE` | قبل: INDEX SKIP SCAN + SORT (Cost 3)؛ بعد: INDEX RANGE SCAN بلا SORT (Cost 2)؛ العميل 1: 6 دفعات والعميل 2: 4 دفعات | `B9_*.txt` |
| **B10** | تقرير المخاطر + الفهرس المغطي + الخطتان | 3 صفوف (165 / 50 / 25)؛ قبل: FULL SCAN (Cost 11)؛ بعد: INDEX RANGE SCAN بلا TABLE ACCESS على `LOAN_PAYMENT` (Cost 9) بلا تلميح | `B10_*.txt` |
| **B11** | جلستان حقيقيتان: المسار الساذج ثم المسار المصحح | الساذج: `ORA-00060` في الجلسة A وB تكمل (101=25300/102=7700) ثم `ROLLBACK`؛ المصحح: 101=24800 و102=8200 بلا خطأ | `B11_*.txt` |

## 5.2 الأرقام المرجعية المتقاطعة

تستخدم هذه القيم للتحقق السريع من أن المخرجات المعروضة في التقرير تطابق اللقطات القانونية في `outputs/` (وهي القيم نفسها التي تُراجع في فحص الجودة النهائي).

{{TCAP:tbl-ref|الأرقام المرجعية القانونية المستخدمة للتحقق المتقاطع بين مهام المشروع ومخرجاتها.}}
| البند | القيم المرجعية القانونية |
|---|---|
| أعداد البذور | `BRANCH 3`، `EMPLOYEE 5`، `CUSTOMER 6`، `EXTERNAL_CUSTOMER 3`، `ACCOUNT 11`، `CUSTOMER_ACCOUNT 13`، `CARD 6`، `LOAN 5`، `LOAN_PAYMENT 12`، `TRANSACTION 15` |
| أرصدة البذور | 101 = 25000، 102 = 8000، 111 = 5000؛ مجموع الأصول 108,200؛ الدين المعتمد 34,000 |
| B1 | 23000 / −2600 / 23500 / 17700 / 7600 / 5000؛ المجموع 74,200 |
| B10 | الصفوف: Loan 3 / 165.00 / 2025-07-10، Loan 4 / 50.00 / 2025-11-20، Loan 1 / 25.00 / 2025-05-15؛ Cost 11 ← 9؛ FULL SCAN ← INDEX RANGE SCAN |
| B2 | 101: 25000 ← 24500، 102: 8000 ← 8500؛ الأخطاء `-20010`، `-20011`، `-20012`، `-20014`، `-20013` |
| B3 | 101: 25000 ← 24880؛ الأخطاء `-20015`… `-20019`، `-20013`، `-20010` |
| B4 | Payment_ID 1016 (7500 PARTIAL)، 1017 (7200 OVERDUE، غرامة 15)، 1020 (0 PAID)؛ أرصدة 101: 24500/24200/17000؛ الأخطاء `-20020`… `-20026` |
| B5 | 1027 (15000، رصيد 7000)، ثم 1028 (14000، رصيد 6000)؛ الأخطاء `-20021`، `-20022`، `-20024` |
| B6 | الحساب التجريبي 1000 (الرقم 901): 3 صفوف تدقيق؛ مسار العمل يُلغى بـ `ROLLBACK`؛ 6 صفوف مثبَّتة إجمالاً بعد B7 |
| B7 | `Audit_ID = 10`؛ الحساب 102: 8000 ← 23000 (+15000)؛ الأرصدة بعد التثبيت 101=10000 و102=23000 |
| B8 | 7 أعمدة منخفضة التعددية و4 غير مرشحة؛ المسح الكامل Cost 3؛ الفهرس البتومي بالتلميح Cost 5؛ `DEPOSIT_OVER_100_COUNT = 4`؛ الفهرس التجريبي محذوف |
| B9 | قبل: INDEX SKIP SCAN Cost 3؛ بعد: INDEX RANGE SCAN Cost 2 بلا SORT؛ العميل 1 ← 6 دفعات، العميل 2 ← 4 دفعات |
| B11 | الساذج: `ORA-00060`، الجلستان 211 و213؛ المصحح: 101=24800 و102=8200 |
| A7 | 4 اختبارات إيجابية؛ السلبيات: `ORA-00990` (عند محاولة منح CREATE INDEX)، `ORA-00942`، `ORA-01031`، `ORA-41900` |
| A8 | قبل: Group 2 CURRENT SEQ 18؛ بعد: Group 1 CURRENT SEQ 19؛ أرشيف 13–17 |
| A2 | ملفا تحكم، `controlfile_sequence# 1372`، 43 قسماً، `CHECKPOINT_CHANGE# 2313363`، `ORA-12514` ثم OPEN |
| A3 | 1536 / 832 / 512 / 448 / 128 / 80 / 16 (MB) للمكونات الديناميكية |
| A10 | 10 جداول / 67 عموداً / 77 تعليقاً؛ P10 U4 R15 C74 (18 CHECK مسمّى + 56 NOT NULL)؛ 47 قيداً مسمّى؛ 9 هويات من 1000؛ 16/16 اختباراً |
| A9 | 11 جدولاً (0.69 MB)، 17 فهرساً (1.06 MB)، 2 LOBINDEX (0.13 MB)، 2 LOBSEGMENT (0.5 MB)، 0 خارج `HOMEWORKTS`؛ Data Pump: 11 جدولاً، `AUDIT_LOG` 6 صفوف، `TRANSACTION` 16 صفاً، dump 1,183,744 بايت، 44 ثانية |

## 5.3 دليل إعادة البناء النظيف من الصفر

نُفِّذت إعادة بناء نظيفة كاملة على القاعدة الحية في المرحلة النهائية G6 باتباع الترتيب الموثّق في `sql/00_INSTALL_RUNBOOK.md` (الأقسام 4 و6 و7). الترتيب مهم لأن قوادح الجزء الثاني يجب ألا تكون موجودة أثناء تحميل البذور (وإلا خُصمت الدفعات وسُجّل تدقيق للبذور)، و`test_schema.sql` يحتاج مخططاً فارغاً، و`11_risk_report.sql` يحتاج بذرة نظيفة وبلا أي فهرس إضافي على `LOAN_PAYMENT`، و`14_controlfile_check.sql` يوقف النسخة ويعيد تركيبها. كما أن السياقات مختلفة: بعض السكربتات تُنفَّذ بصلاحية SYSDBA على الـ PDB، وبعضها على جذر CDB، ومعظمها بحساب `homeworku`.

**المتطلبات المسبقة (مرة واحدة لكل جهاز):** Docker Desktop يعمل، حجم دائم `oracle-bank-data`، صورة `gvenzl/oracle-free:23.9-slim`، منفذ المضيف 1522، وربط المستودع `D:\projects\db-bank-system` إلى `/work` داخل الحاوية. الحاوية تُنشأ بالأمر (مع استبدال `<SYS_PASSWORD>` بكلمة مرور محلية لا تُخزَّن في المستودع):

{{CODEBLOCK:code-runbook-docker|أوامر إنشاء الحجم الدائم وتشغيل الحاوية oracle-bank مع ربط المستودع بالمسار /work}}

```powershell
docker volume create oracle-bank-data
docker run -d --name oracle-bank `
  -p 1522:1521 `
  -e ORACLE_PASSWORD=<SYS_PASSWORD> `
  -e ORACLE_PDB=FREEPDB1 `
  -v oracle-bank-data:/opt/oracle/oradata `
  -v "D:\projects\db-bank-system:/work" `
  --restart unless-stopped `
  gvenzl/oracle-free:23.9-slim
```

**المراحل بالترتيب المعتمد (المتحقَّق منه في G6):**

{{TCAP:tbl-phases|مراحل إعادة البناء النظيف بالترتيب المعتمد: الحساب والسكربتات والمخرجات المتوقعة.}}
| المرحلة | الحساب / السياق | السكربتات بالترتيب | المخرجات والملاحظات |
|---|---|---|---|
| **1** | SYSDBA على `FREEPDB1` | `01_osama/01_environment.sql` | A1 `HOMEWORKTS`، A4 `HOMEWORKTEMP`، A5 `HOMEWORKPF` + `RESOURCE_LIMIT`، A6 `homeworku` + 3 صلاحيات؛ `A1_*, A4_*, A5_*, A6_user_*` (لقطة A6 = 3 صلاحيات، نظيفة فقط على قاعدة جديدة) |
| **2** | `homeworku` | `01_osama/02_schema.sql` | إعادة تهيئة مدمرة: حذف العرض و`AUDIT_LOG` والجداول العشرة ثم إنشاء 10 جداول و77 تعليقاً (بلا SPOOL) |
| **2b** | `homeworku` | `01_osama/test_schema.sql` | يجب أن يعمل على المخطط الفارغ قبل البذور؛ `A10_*.txt`؛ المتوقع `ALL TESTS PASSED` و9/9 هويات من 1000 |
| **3** | `homeworku` | `02_muhammad/03_seed_data.sql` | البذور + الإحصاءات + كتلة التحقق؛ `seed_verification.txt`؛ لا يُعاد بعد المرحلة 4 |
| **3b** | SYSDBA ثم `homeworku` | `02_muhammad/04_role_and_grants.sql` ← `04_role_tests.sql` | A7: `HOMEWORK_OTHER` في `USERS`، `HOMEWORK_ROLE`، `EXECUTE ON DBMS_LOCK`؛ `A7_role_*.txt` (4 أخطاء متوقعة في الاختبارات السلبية) |
| **3c** | SYSDBA على PDB | `01_osama/01b_part2_grants.sql` | منح `CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW`؛ `A6_part2_grants.txt` (3 ← 6 صلاحيات مباشرة) |
| **3d** | `homeworku` | `02_muhammad/07_bitmap_demo.sql` | B8: التعددية والعرض التجريبي على حالة البذور قبل B7؛ `B8_*.txt` |
| **4** | `homeworku` | `03_alaa/09_deadlock_demo.sql`، `03_alaa/08_accounts_plsql.sql`، `04_yassin/10_loans_plsql.sql`، `04_yassin/11_risk_report.sql`، `05_amjad/12_audit_log.sql` | تثبيت كل وحدات PL/SQL و`AUDIT_LOG` والقوادح؛ خطة B10 الأساسية والفهرس المغطي تُلتقط هنا على بذرة نظيفة؛ `B0_compile.txt`، `B4_B5_compile.txt`، `B10_*.txt`، `B6_compile.txt` |
| **4b** | `homeworku` (يدوي، جلستان) | `03_alaa/09_deadlock_demo.sql` (الإجراء التجريبي) | إعادة التقاط `B11_*.txt` إن لزم: الجلسة A `P_TRANSFER_NAIVE_DEMO(101,102,500,12)` والجلسة B `(102,101,300,12)` ثم المسار المصحح؛ قبل أن تثبّت المرحلة 5 تحويل B7 |
| **5** | `homeworku` | `03_alaa/08_accounts_tests.sql`، `04_yassin/10_loans_tests.sql`، `05_amjad/12_audit_tests.sql`، `05_amjad/13_daily_query_tuning.sql` | اختبارات B1–B5 (مع تراجع)؛ B6 والتجربة المثبَّتة B7 (101=10000، 102=23000)؛ B9 قبل/بعد |
| **6** | SYSDBA على جذر CDB | `02_muhammad/05_redo_log.sql`، `05_amjad/14_controlfile_check.sql`، `05_amjad/15_memory_components.sql` | A8 تبديل Redo (يرفض داخل PDB بـ `ORA-65040`)؛ A2 يوقف النسخة ويعيد فتحها؛ A3 الذاكرة؛ `A8_*`، `A2_*`، `A3_*` |
| **7** | SYSDBA على PDB ثم Windows | `02_muhammad/06_backup_precheck.sql` ← `06_datapump_export.cmd` | A9: الدليل والمنح و`ARCHIVELOG` والمقاطع (11 جدولاً/17 فهرساً/2 LOB)؛ Data Pump بحساب `SYSTEM` (`SCHEMAS=HOMEWORKU`) ← `A9_*` |
| **7b** | RMAN (صورة كاملة) | `02_muhammad/06_rman_backup.rman` | مؤجَّل: ملف `rman` غير موجود في الصورة `-slim`؛ يُنفَّذ على `gvenzl/oracle-free:23.9` الكاملة أو Oracle كامل مع `log=outputs/02_muhammad/A9_rman_backup.log` |
| **8** | — | `report/` | هذا التقرير النهائي (DOCX + PDF) وأصوله ومولّده — G6 |

**الأوامر الكاملة (مختصرة بقصر الأسطر):**

{{CODEBLOCK:code-runbook-cmds|أوامر PowerShell لإعادة البناء بالترتيب المتحقَّق منه (استبدل <SYS_PASSWORD> بكلمة المرور المحلية)}}

```powershell
$SYS = "sys/<SYS_PASSWORD>@//localhost:1521/FREEPDB1"
$HW  = "homeworku/Homework2026@//localhost:1521/FREEPDB1"
# Phase 1: SYSDBA on the PDB
docker exec -i oracle-bank sqlplus -S $SYS as sysdba "@/work/sql/01_osama/01_environment.sql"
# Phase 2 / 2b: homeworku
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/01_osama/02_schema.sql"
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/01_osama/test_schema.sql"
# Phase 3: seed data
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/02_muhammad/03_seed_data.sql"
# Phase 3b: A7 role, grants and tests
docker exec -i oracle-bank sqlplus -S $SYS as sysdba "@/work/sql/02_muhammad/04_role_and_grants.sql"
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/02_muhammad/04_role_tests.sql"
# Phase 3c: Part 2 prerequisite grants
docker exec -i oracle-bank sqlplus -S $SYS as sysdba "@/work/sql/01_osama/01b_part2_grants.sql"
# Phase 3d: B8 bitmap demo
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/02_muhammad/07_bitmap_demo.sql"
# Phase 4: install Part 2 modules
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/03_alaa/09_deadlock_demo.sql"
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/03_alaa/08_accounts_plsql.sql"
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/04_yassin/10_loans_plsql.sql"
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/04_yassin/11_risk_report.sql"
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/05_amjad/12_audit_log.sql"
# Phase 5: tests
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/03_alaa/08_accounts_tests.sql"
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/04_yassin/10_loans_tests.sql"
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/05_amjad/12_audit_tests.sql"
docker exec -i oracle-bank sqlplus -S $HW "@/work/sql/05_amjad/13_daily_query_tuning.sql"
# Phase 6: CDB-root scripts (OS auth; A2 bounces the instance)
docker exec -i oracle-bank sqlplus -S / as sysdba "@/work/sql/02_muhammad/05_redo_log.sql"
docker exec -i oracle-bank sqlplus -S / as sysdba "@/work/sql/05_amjad/14_controlfile_check.sql"
docker exec -i oracle-bank sqlplus -S / as sysdba "@/work/sql/05_amjad/15_memory_components.sql"
# Phase 7: A9 precheck + Data Pump (SYSTEM)
docker exec -i oracle-bank sqlplus -S $SYS as sysdba "@/work/sql/02_muhammad/06_backup_precheck.sql"
$env:SYS_PASSWORD = "<SYS_PASSWORD>"; cmd /c "sql\02_muhammad\06_datapump_export.cmd"
```

> ملاحظة: المخرجات المعروضة في هذا التقرير هي اللقطات القانونية المحفوظة في المستودع. إعادة تشغيل المراحل تولّد مخرجات مكافئة لكنها تختلف في التفاصيل المتقلبة (أرقام الهوية والتواريخ وأسماء التسلسلات `ISEQ$$_…` وأرقام Redo و`CHECKPOINT_CHANGE#` وأرقام الذاكرة ورسائل «أُنشئ / موجود مسبقاً»)، لذلك لا تُستبدل اللقطات القانونية بنتائج تشغيل جديد إلا بقرار موثّق.

**حالة قاعدة البيانات بعد إعادة البناء النهائية المتحقَّق منها:** 11 جدولاً (10 + `AUDIT_LOG`)، دالة واحدة، 3 إجراءات (منها `P_TRANSFER_NAIVE_DEMO` التجريبي)، منظور واحد، 13 قادحاً (3 + 10 تدقيق)، 19 فهرساً، 10 تسلسلات؛ `USER_ERRORS` فارغ. صلاحيات `homeworku` المباشرة 6 (`CREATE SESSION, CREATE TABLE, CREATE SEQUENCE, CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW`)، مع الدور `HOMEWORK_ROLE` وصلاحيتي `EXECUTE ON SYS.DBMS_LOCK` و`READ, WRITE ON DIRECTORY HOMEWORK_BACKUP_DIR`. البيانات النهائية بعد المرحلة 5: `101 = 10000` و`102 = 23000`، و`TRANSACTION = 16` صفاً، و`LOAN_PAYMENT = 12`، و`AUDIT_LOG = 6` صفوف مثبَّتة. قائمة التحقق الكاملة (بنداً بنداً مع الدليل) في `sql/00_INSTALL_RUNBOOK.md` §6.

## 5.4 أبرز الدروس التشغيلية من إعادة البناء

سجّلت إعادة البناء النهائية والمراجعة المستقلة عدداً من السلوكيات العملية المهمة في Oracle 23ai Free، دوّنها الفريق في `sql/00_INSTALL_RUNBOOK.md` §7 وتلخّصها الخاتمة:

- منفذ المضيف 1521 مشغول بخدمة Oracle XE محلية، لذلك يعمل الحاوية على المنفذ **1522** (والداخل يبقى 1521).
- `CREATE TABLESPACE` في 23ai Free افتراضياً **BIGFILE** ويرفض ثلاثة ملفات (`ORA-32774`)، لذلك لزم `SMALLFILE` في A1.
- أعمدة `IDENTITY` تتطلب صلاحية `CREATE SEQUENCE`، وكائنات PL/SQL تتطلب `CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW`؛ لذلك مُنحت `homeworku` 3 صلاحيات في A6 و3 إضافية عبر `01b_part2_grants.sql`، ولا شيء غيرها.
- `ALTER SYSTEM SWITCH LOGFILE` يرفع `ORA-65040` داخل الـ PDB فيجب تنفيذه من جذر CDB، وكذلك فحص ملفات التحكم (A2) وعروض الذاكرة.
- `expdp` بحساب `HOMEWORKU` يفشل بـ `ORA-02391` لأن الـ Profile يسمح بجلستين وData Pump يفتح ثلاثاً؛ الحل تشغيله بحساب `SYSTEM` مع `SCHEMAS=HOMEWORKU`.
- `test_schema.sql` يجب أن يُنفَّذ على مخطط فارغ فور `02_schema.sql` وقبل البذور؛ و`03_seed_data.sql` لا يُعاد بعد تركيب القوادح؛ و`12_audit_tests.sql` يثبّت تحويل B7 ولا يُعاد دون إعادة تهيئة.
- `11_risk_report.sql` و`13_daily_query_tuning.sql` يحذفان فهرسهما في البداية إن وُجد، فتبقى خطتا «قبل» صادقتين عند إعادة التشغيل.
