# القسم الخامس — التدقيق وتحسين الأداء ومراقبة النسخة (أمجد)

> **الخطوة 5 — بوابة G5 (تم التنفيذ الفعلي على Oracle Database 23ai Free داخل الحاوية `oracle-bank`).** المهام المغطّاة: **A2، A3، B6، B7، B9**.
> الملفات: `sql/05_amjad/12_audit_log.sql`، `12_audit_tests.sql`، `13_daily_query_tuning.sql`، `14_controlfile_check.sql`، `15_memory_components.sql`، `render_outputs.py`.
> المخرجات الفعلية (`outputs/05_amjad/`): `A2_controlfile_mount.txt`، `A3_*.txt`، `B6_compile.txt`، `B6_account_demo.txt`، `B6_business_flow.txt`، `B7_query.txt`، `B9_*.txt` (+ نسخ `.png`).

---

## 1. بيئة التنفيذ والمدخلات

| البند | القيمة |
|---|---|
| نظام إدارة القواعد | Oracle Database 23ai Free داخل Docker (`oracle-bank` / CDB `FREE` / PDB `FREEPDB1`) |
| حساب التطبيق | `homeworku / Homework2026` لمهام B6/B7/B9 |
| حساب الإدارة | SYSDBA على جذر CDB لمهام A2/A3 لأن ملفات التحكم وعروض `V$` تخص النسخة |
| المدخلات من ياسين (G4) | قادح الدفعة والمنظور والفهرس المغطي `IX_LP_OVERDUE_COVER` مثبّتة، والبذرة أُعيدت بعد اختبارات القروض |

---

## A2 — فحص ملفات التحكم قبل فتح قاعدة البيانات

**السؤال الأصلي:**
> كيف يمكننا فحص ملفات التحكم قبل فتح قاعدة البيانات لكافة المستخدمين، طباعة الخرج.

ملف التحكم ملف ثنائي يحفظ البنية الفيزيائية: مواقع ملفات البيانات والـ Redo والمساحات وأرقام التسلسل ونقاط التحقق وبيانات RMAN. مكانه من المعلمة `CONTROL_FILES`. في قاعدة متعددة المستأجرين يخص ملف التحكم الـ CDB، لذلك نُفّذ الفحص كـ SYSDBA على الجذر.

**ما تم تنفيذه فعلياً** (`14_controlfile_check.sql`):
1. `SHUTDOWN IMMEDIATE` ثم `STARTUP MOUNT` — النسخة أصبحت `MOUNTED` وقاعدة `FREE` حالتها `MOUNTED`.
2. `SHOW PARAMETER control_files` أظهر نسختين: `/opt/oracle/oradata/FREE/control01.ctl` و`control02.ctl`.
3. `V$CONTROLFILE`: الملفان بحالة فارغة (طبيعية)، حجم الكتلة 16384، و`FILE_SIZE_BLKS=1144`.
4. `V$DATABASE` أثناء التركيب: `CONTROLFILE_TYPE=CURRENT`، الرقم التسلسلي `1372`، تاريخ الإنشاء `30-AUG-26`، `CHECKPOINT_CHANGE#=2313363`.
5. `V$CONTROLFILE_RECORD_SECTION`: 43 قسماً منها `DATAFILE` و`TABLESPACE` و`REDO LOG` و`ARCHIVED LOG` و`BACKUP SET` و`RMAN CONFIGURATION`.
6. محاولة اتصال `homeworku` أثناء عدم الفتح فشلت بـ `ORA-12514` لأن خدمة `FREEPDB1` غير مسجّلة لدى المستمع قبل فتح القاعدة.
7. `ALTER DATABASE OPEN` ثم `ALTER PLUGGABLE DATABASE ALL OPEN`. التحقق النهائي: `FREE READ WRITE` و`FREEPDB1 READ WRITE`. لم تُترك القاعدة في MOUNT.

**المخرج:** `A2_controlfile_mount.txt`.

---

## A3 — الحجم الفعلي المخصص لمكونات الذاكرة

**السؤال الأصلي:**
> اكتب استعلام يعرض الحجم الفعلي المخصص حالياً لكل مكون من مكونات الذاكرة، طباعة الخرج.

الاستعلامات نُفّذت كـ SYSDBA على جذر CDB مع `CON_ID=0` حتى لا تتكرر صفوف الـ PDB. في هذه النسخة عمود `V$SGA` اسمه `VALUE` وليس `BYTES`.

**`V$MEMORY_DYNAMIC_COMPONENTS` (ميغابايت حالياً):** SGA Target 1536، DEFAULT buffer cache 832، PGA Target 512، shared pool 448، java pool 128، Shared IO Pool 80، large pool 16.

**`V$SGAINFO`:** Maximum SGA Size 1529.02، Buffer Cache Size 912، Shared Pool Size 448، Java Pool 128، Shared IO Pool 80، Large Pool 16، Fixed SGA Size 4.7، Redo Buffers 4.32، Free SGA Memory Available 16، Granule Size 16.

**`V$SGA`:** Fixed Size 4.7، Variable Size 608، Database Buffers 912، Redo Buffers 4.32.

**`V$PGASTAT`:** aggregate PGA target parameter 512، aggregate PGA auto target 123.73، total PGA inuse 376.69، total PGA allocated 423.54، maximum PGA allocated 486.26، total freeable PGA memory 17.63. الاسم `free PGA memory left` غير موجود في هذا الإصدار فاستُخدم `total freeable PGA memory`.

**المعاملات:** `sga_target=1610612736`، `sga_max_size=1610612736`، `pga_aggregate_target=536870912`، `memory_target=0`، `memory_max_target=0` (إدارة آلية للذاكرة غير مفعّلة؛ SGA وPGA مضبوطان يدوياً).

**وظيفة المكونات:** Buffer Cache يخزّن كتل البيانات، Redo Log Buffer يحفظ متجهات التغيير قبل LGWR، Shared Pool يضم Library Cache وDictionary Cache، Large Pool للتنفيذ المتوازي وRMAN والخادم المشترك، Java Pool لكود Java داخل القاعدة، Fixed SGA للبنى الداخلية والأقفال، وPGA ذاكرة خاصة بكل جلسة للفرز والربط وحالة الجلسة.

**المخرجات:** `A3_memory_dynamic_components.txt`، `A3_sgainfo.txt`، `A3_sga.txt`، `A3_pgastat.txt`، `A3_memory_parameters.txt`.

---

## B6 — سجل التدقيق JSON لكل الجداول والعمليات

**السؤال الأصلي:**
> بناء سجل متابعة لكافة الجداول ولكافة العمليات يخزن ضمنه القيم القديمة والجديدة للسجلات بصيغة حقل JSON مع تحديد نوع العملية وتاريخ وزمن العملية والحساب الذي تم من خلاله تنفيذ العملية، يجب بناء الجدول ومتابعة جدول الحسابات كمثال تجريبي.

أُنشئ الجدول `AUDIT_LOG` بالتصميم الثابت (هوية تبدأ من 1، نوع العملية، الوقت، `DB_User` الافتراضي `USER`، `Record_ID`، والقيم القديمة/الجديدة JSON). ثم عشرة قوادح `AFTER INSERT OR UPDATE OR DELETE FOR EACH ROW`:  
`TRG_AUDIT_BRANCH`، `TRG_AUDIT_EMPLOYEE`، `TRG_AUDIT_CUSTOMER`، `TRG_AUDIT_ACCOUNT`، `TRG_AUDIT_CUSTOMER_ACCOUNT`، `TRG_AUDIT_CARD`، `TRG_AUDIT_LOAN`، `TRG_AUDIT_LOAN_PAYMENT`، `TRG_AUDIT_TRANSACTION`، `TRG_AUDIT_EXTERNAL_CUSTOMER`.  
كلها `ENABLED` و`USER_ERRORS` فارغ. لا يوجد قادح على `AUDIT_LOG` نفسه.

مفاتيح JSON أسماء الأعمدة بأحرف كبيرة. التواريخ حُوّلت بـ `TO_CHAR`. `CUSTOMER_ACCOUNT` يستخدم `Customer_ID-Account_ID`. لا يوجد `COMMIT` داخل القادح: صف التدقيق جزء من معاملة الـ DML.

**ملاحظة إصدار:** في Oracle 23.9 داخل هذه الحاوية، إسناد `JSON_OBJECT(... RETURNING CLOB)` مباشرة إلى متغير PL/SQL يرفع `PLS-00684`. لذلك بُني الـ JSON بـ `SELECT JSON_OBJECT(... NULL ON NULL RETURNING CLOB) INTO ... FROM dual` مع الإبقاء على `RETURNING CLOB` و`NULL ON NULL`.

**مثال الحسابات الفعلي:**
- إدراج الحساب `901` ولّد `Account_ID=1000`: صف `INSERT`، القديم فارغ، الجديد JSON فيه `"BALANCE": 1000`، المستخدم `HOMEWORKU`.
- تعديل الرصيد `+250`: صف `UPDATE` قديم 1000 وجديد 1250.
- حذف الحساب: صف `DELETE` بالقديم فقط والجديد فارغ.
- عُرض JSON منسّقاً بـ `JSON_QUERY(... PRETTY)`.

**تغطية مسارات العمل (ثم `ROLLBACK`):** تحويل 100 من 101 إلى 102 سجّل تحديثي `ACCOUNT` (25000→24900 و8000→8100) وإدراج `TRANSACTION`. ثم دفعة 500 عبر منظور ياسين سجّلت `LOAN_PAYMENT` بالمتبقي النهائي `15500` والحالة `PARTIAL` بعد قادح B4، وتحديث رصيد 102 من 8100 إلى 7600. بعد التراجع اختفت صفوف هذا المسار من `AUDIT_LOG` لأن التدقيق معاملاتي.

**المخرجات:** `B6_compile.txt`، `B6_account_demo.txt`، `B6_business_flow.txt`.

---

## B7 — استعلام التعديلات التي زاد بها الرصيد أكثر من 10,000

**السؤال الأصلي:**
> اكتب استعلام يعرض التعديلات التي زاد بها الرصيد بأكثر من 10.000 طباعة الخرج.

الاستعلام يقرأ `AUDIT_LOG` لصفوف `ACCOUNT` ذات العملية `UPDATE` فقط، ويستخرج `BALANCE` من JSON القديم والجديد بـ `JSON_VALUE ... RETURNING NUMBER`، ويعرض الصفوف التي يكون فيها الجديد − القديم أكبر من 10000. `JSON_VALUE` لازم لأن الرصيد داخل نص JSON وليس عموداً مستقلاً. الإدراج والحذف مستبعدان لأن أحدهما بلا قديم والآخر بلا جديد.

**التجربة الفعلية على أرصدة البذرة:**
```sql
P_TRANSFER_FUNDS(101, 102, 15000, 'B7 demo - large transfer');
COMMIT;
```
الأرصدة بعد التحويل: `101=10000`، `102=23000`.  
نتيجة الاستعلام: **صف واحد** — `Audit_ID=10`، الحساب `102`، القديم `8000`، الجديد `23000`، الزيادة `15000`، المستخدم `HOMEWORKU`. تعديل الحساب 101 ظهر في السجل بانخفاض 15000 فاستبعده الشرط.

**المخرج:** `B7_query.txt`.

---

## B9 — تحسين الاستعلام اليومي لدفعات قروض عميل محدد

**السؤال الأصلي:**
> يتم بشكل يومي ومتكرر الاستعلام عن دفعات القروض لعميل معين كيف يمكننا تحسين أداء هذا الاستعلام، طباعة خطة التنفيذ قبل وبعد.

الاستعلام يستخدم متغير ربط `:customer_id` ويعيد دفعات العميل مرتبة `Payment_Date DESC, Payment_ID DESC`.

**الخطة قبل فهرس أمجد (بعد وجود فهرس ياسين المغطي):** المحسّن لم يختر `TABLE ACCESS FULL`. لأن `IX_LP_OVERDUE_COVER` يحتوي `Customer_ID` في العمود الثالث، استخدم `INDEX SKIP SCAN` على ذلك الفهرس ثم `TABLE ACCESS BY INDEX ROWID BATCHED` ثم `SORT ORDER BY`. التكلفة `Cost=3`. هذا موثّق كما اختارته القاعدة فعلياً؛ فهرس يبدأ بـ `Late_Fee` لا يخدم شرط العميل والترتيب كما يفعل الفهرس المركب المطلوب.

**الفهرس المنشأ:**
```sql
CREATE INDEX IX_LOAN_PAYMENT_CUST_DATE ON LOAN_PAYMENT (Customer_ID, Payment_Date DESC, Payment_ID DESC);
```
قاموس الأعمدة يعرض العمودين التنازليين بالاسمين الداخليين `SYS_NC00011$` و`SYS_NC00012$` لأنهما تعبيران تنازليان. بعد جمع الإحصاءات اختار المحسّن `INDEX RANGE SCAN` على `IX_LOAN_PAYMENT_CUST_DATE` ثم `TABLE ACCESS BY INDEX ROWID`، **واختفى** `SORT ORDER BY`. التكلفة `Cost=2`. الخطة مع التلميح مطابقة.

نتيجة الاستعلام: العميل 1 أعاد 6 دفعات والعميل 2 أعاد 4 دفعات، مرتبة من الأحدث.

لم يُجعل الفهرس مغطياً لكل الأعمدة المختارة حتى لا يتضخم على الإدراج اليومي. متغير الربط يسمح بإعادة استخدام الخطة. صيانة الفهرس تضيف كلفة صغيرة عند الكتابة مقابل تسريع قراءة يومية متكررة.

**المخرجات:** `B9_explain_before.txt`، `B9_index_created.txt`، `B9_explain_after.txt`، `B9_query_output.txt`.

---

## حالة القاعدة عند التسليم

بعد A2 القاعدة مفتوحة: `FREE READ WRITE` و`FREEPDB1 READ WRITE`. تحويل B7 مثبّت: `101=10000` و`102=23000`. في `AUDIT_LOG` ستة صفوف ملتزمة (3 لتجربة الحساب + 3 لتحويل B7). لإعادة البذرة النظيفة يلزم إعادة تحميل `03_seed_data.sql` بعد تعطيل/إعادة تركيب الوحدات حسب دليل إعادة البناء.
