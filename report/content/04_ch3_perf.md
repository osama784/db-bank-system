# الفصل الثالث — الاستعلامات والفهارس وتحسين الأداء (B7–B10)

يجمع هذا الفصل المهام الأربع المتعلقة بالاستعلامات والفهارس وخطط التنفيذ: استعلام التعديلات التي زاد بها الرصيد أكثر من 10,000 على سجل التدقيق (B7)، وتحليل أعمدة الفهارس البتومية Bitmap (B8)، وتحسين الاستعلام اليومي لدفعات قروض عميل محدد (B9)، وتقرير المخاطر والتحصيل مع الفهرس المغطي (B10). الخطط المعروضة كلها مأخوذة من `EXPLAIN PLAN` الفعلي على Oracle 23ai Free ومن ملفات `outputs/` القانونية، ولم تُختلق أي تكلفة أو إحصائية تشغيل.

{{TCAP:tbl-b-ch3-map|مهام الفصل الثالث: الاستعلام أو الفهرس، الملف، والمخرجات المرجعية.}}
| المهمة | الموضوع | ملف الكود | المخرجات المرجعية |
| --- | --- | --- | --- |
| B7 | التعديلات التي زاد بها الرصيد > 10,000 من `AUDIT_LOG` | `sql/05_amjad/12_audit_tests.sql` | `B7_query.txt` |
| B8 | تحليل أعمدة Bitmap Indexes وعرض تجريبي | `sql/02_muhammad/07_bitmap_demo.sql` | `B8_cardinalities.txt`، `B8_bitmap_demo_plan.txt` |
| B9 | تحسين الاستعلام اليومي لدفعات قروض عميل محدد | `sql/05_amjad/13_daily_query_tuning.sql` | `B9_explain_before.txt`، `B9_index_created.txt`، `B9_explain_after.txt`، `B9_query_output.txt` |
| B10 | تقرير المخاطر والتحصيل والفهرس المغطي | `sql/04_yassin/11_risk_report.sql` | `B10_query_output.txt`، `B10_explain_before.txt`، `B10_index_created.txt`، `B10_explain_after.txt` |

## B7 — استعلام التعديلات التي زاد بها الرصيد أكثر من 10,000

**السؤال الأصلي:**

> اكتب استعلام يعرض التعديلات التي زاد بها الرصيد بأكثر من 10.000 طباعة الخرج.

**الشرح:** يقرأ الاستعلام جدول التدقيق `AUDIT_LOG` لصفوف الجدول `ACCOUNT` ذات العملية `UPDATE` فقط، ويستخرج قيمة `BALANCE` من JSON القديم والجديد بواسطة `JSON_VALUE(... RETURNING NUMBER)`، ثم يعرض الصفوف التي يكون فيها الفرق (الجديد − القديم) أكبر من `10000`. استخدام `JSON_VALUE` ضروري لأن الرصيد مخزَّن داخل نص JSON وليس عموداً مستقلاً؛ واستبعاد `INSERT` و`DELETE` ضروري لأن الأول بلا قيمة قديمة والثاني بلا قيمة جديدة. صفوف `UPDATE` الخاصة بتحويل التحقق (زيادة 15,000 على الحساب 102 في تجربة B7) هي وحدها التي تحقق الشرط، أما صف الحساب 101 (انخفاض 15,000) فيُستبعد لأن الزيادة فيه سالبة.

**التجربة الفعلية على أرصدة البذرة (من `12_audit_tests.sql`):** نُفِّذ التحويل `P_TRANSFER_FUNDS(101, 102, 15000, 'B7 demo - large transfer')` ثم `COMMIT`؛ فأصبحت الأرصدة `101 = 10000` و`102 = 23000` (بعد أن كانت 25000 و8000)، وسجّلت قوادح التدقيق صفَّي تحديث للحسابين وصف إدراج للحركة.

**الكود (`sql/05_amjad/12_audit_tests.sql` — تنفيذ التحويل المثبَّت ثم استعلام الزيادة > 10000):**

{{CODE:code-b7|sql/05_amjad/12_audit_tests.sql|124|157|تنفيذ تحويل 15,000 من 101 إلى 102 ثم استعلام صفوف التدقيق التي زاد بها الرصيد أكثر من 10,000 — `sql/05_amjad/12_audit_tests.sql`}}

**النتيجة الفعلية (`outputs/05_amjad/B7_query.txt`):**

{{TCAP:tbl-b7|نتيجة B7 الفعلية: صف واحد يحقق الزيادة > 10,000، ثم كل صفوف UPDATE على ACCOUNT لبيان استبعاد الانخفاض.}}
| Audit_ID | العملية | الحساب | الرصيد القديم | الرصيد الجديد | مقدار التغيير | ضمن نتيجة الاستعلام؟ |
|---:|---|---:|---:|---:|---:|---|
| 10 | `UPDATE` | 102 | 8000 | 23000 | **+15000** | **نعم** — الصف الوحيد الناتج |
| 9 | `UPDATE` | 101 | 25000 | 10000 | −15000 | لا (انخفاض) |
| 2 | `UPDATE` | 1000 | 1000 | 1250 | +250 | لا (أقل من 10,000) |

- نتيجة الاستعلام الفعلية: **صف واحد** — `Audit_ID = 10`، الزمن `2026-12-26 15:26:30`، المستخدم `HOMEWORKU`، الحساب `102`، القديم `8000`، الجديد `23000`، الزيادة `15000`.
- الأرصدة بعد التجربة المثبَّتة: `101 = 10000` و`102 = 23000` (وهي حالة القاعدة النهائية بعد المرحلة 5؛ لإعادة البذرة النظيفة يلزم إعادة التحميل حسب دليل إعادة البناء).

{{FIG:fig-b7|outputs/05_amjad/B7_query.png|مخرجات B7: الأرصدة قبل وبعد التحويل 15,000، ونتيجة استعلام الزيادة > 10000 (صف واحد Audit_ID=10)، ثم كل صفوف UPDATE على ACCOUNT (`outputs/05_amjad/B7_query.txt`).}}

## B8 — تحليل الجداول والحقول المناسبة لفهارس Bitmap

**السؤال الأصلي:**

> حدد الجداول والحقول الممكن بناء Indexes Bitmap عليها مع توضيح الأسباب.

**ما هو Bitmap Index؟** يخزّن الفهرس البتومي **مصفوفة بتّات (Bitmap)** لكل قيمة مميّزة في العمود (بت واحد لكل صف) بدلاً من شجرة `B-tree` من أزواج `(key, rowid)`. وينجح عند تحقق شرطين معاً: **تعددية منخفضة (Low Cardinality)**، أي عدد قيم مميّزة صغير مقارنة بعدد الصفوف، و**عبء عمل للقراءة أساساً (OLAP / تقارير)** حيث تُدمج شروط متعددة بعمليات بتّية سريعة. الفهارس البتومية ضعيفة في بيئات OLTP لأن تعديل صف واحد يقفل شريحة واسعة من الفهرس ويزيد كلفة الصيانة.

**نتائج التعددية الفعلية على البيانات التجريبية (`B8_cardinalities.txt`):**

{{TCAP:tbl-b8-card|قيم التعددية الفعلية لكل عمود مرشّح وغير مرشّح لفهرس Bitmap على بيانات البذور.}}
| الجدول.العمود | الفئة | عدد الصفوف | القيم الفعلية المميّزة | Domain المسموح |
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
| `EXTERNAL_CUSTOMER.IBAN_NUMBER` | غير مرشّح (عالية) | 3 | 3 | معرّف خارجي شبه فريد (B-tree) |

**الأسباب والاستنتاج:**
- الأعمدة السبعة الأولى قيمها من نطاق محدود وصغير (2–4 قيم) وتُستخدم عادة في شروط تصفية وتحليلات تجميع (تقارير الحركات حسب النوع، البطاقات حسب الحالة، القروض حسب الحالة، الحسابات حسب النوع، الدفعات حسب الحالة، الموظفون حسب المسمى)؛ لذلك هي المرشحة طبيعياً لفهارس Bitmap في مستودع تقارير للقراءة.
- الأعمدة الأربعة الأخيرة (أرقام الحسابات والبطاقات والبريد الإلكتروني وIBAN) عالية التفرّد (قيمة مميزة لكل صف تقريباً)، والفهرس البتومي عليها يتضخم بلا فائدة انتقائية، لذا الأنسب لها فهرس `B-tree` فريد كما أنشأته القيود `UQ_ACCOUNT_NUMBER` و`UQ_CARD_NUMBER` و`UQ_CUSTOMER_EMAIL`.
- **المفاتيح الأجنبية ليست مرشحة لـ Bitmap:** أعمدة مثل `Customer_ID` و`Account_ID` و`Loan_ID` و`Loan_Payment` ليست مرشحة رغم صغر نطاقها ظاهرياً في البذور، لأنها أعمدة ربط (Joins) وقيود مفاتيح تُستخدم للبحث المباشر والإدراج المتكرر، والـ B-tree هو الأنسب لها.
- **تحذير OLTP:** لا يُترك Bitmap Index على جداول المعاملات التشغيلية (`TRANSACTION`، `ACCOUNT`، `LOAN_PAYMENT`) لأن تعديل صف واحد يقفل شريحة البتوم الخاصة بالقيمة فيحجب العمليات المتزامنة الأخرى؛ بل يقتصر استخدامه على نسخة تقارير/مستودع بيانات للقراءة فقط.

**الكود (`sql/02_muhammad/07_bitmap_demo.sql` — استعلامات التعددية، الأسطر 23–76):**

{{CODE:code-b8-card|sql/02_muhammad/07_bitmap_demo.sql|23|76|استعلامات قياس التعددية الفعلية للأعمدة المرشحة وغير المرشحة — `sql/02_muhammad/07_bitmap_demo.sql`}}

**الكود (`sql/02_muhammad/07_bitmap_demo.sql` — العرض التجريبي المؤقت لفهرس Bitmap ثم حذفه، الأسطر 104–170):**

{{CODE:code-b8-demo|sql/02_muhammad/07_bitmap_demo.sql|104|170|إنشاء فهرس Bitmap مؤقت على TRANSACTION(Transaction_Type) وشرح الخطة الافتراضية والمجبَرة بالتلميح ثم حذف الفهرس — `sql/02_muhammad/07_bitmap_demo.sql`}}

**نتيجة العرض التجريبي الفعلية (`B8_bitmap_demo_plan.txt`):**

{{TCAP:tbl-b8-plan|مقارنة الخطة الافتراضية والخطة بالتلميح للفهرس البتومي التجريبي على TRANSACTION.}}
| البند | الخطة الافتراضية (دون تلميح) | الخطة بالتلميح `/*+ INDEX(transaction BIX_TXN_TYPE_DEMO) */` |
|---|---|---|
| العملية | `TABLE ACCESS FULL` على `TRANSACTION` | `BITMAP INDEX SINGLE VALUE` على `BIX_TXN_TYPE_DEMO` ← `BITMAP CONVERSION TO ROWIDS` ← `TABLE ACCESS BY INDEX ROWID BATCHED` على `TRANSACTION` |
| المرشّحات | `filter("TRANSACTION_TYPE"='DEPOSIT' AND "AMOUNT">100)` | `access("TRANSACTION_TYPE"='DEPOSIT')` ثم `filter("AMOUNT">100)` |
| التكلفة (Cost) | **3** | **5** |
| سبب اختيار الخطة | الجدول صغير (15 صفاً) فالمسح الكامل أرخص | التلميح يجبر استخدام الفهرس البتومي |
| النتيجة | `DEPOSIT_OVER_100_COUNT = 4` | العدد نفسه 4 |
| التنظيف | حُذف الفهرس التجريبي: `REMAINING_DEMO_INDEXES = 0` | لا يُترك أي فهرس Bitmap على جدول OLTP |

{{FIG:fig-b8-card|outputs/02_muhammad/B8_cardinalities.png|مخرجات B8 — قيم التعددية الفعلية وتوزيع القيم لكل عمود مرشّح (`outputs/02_muhammad/B8_cardinalities.txt`).}}

{{FIG:fig-b8-plan|outputs/02_muhammad/B8_bitmap_demo_plan.png|مخرجات B8 — خطة المسح الكامل (Cost 3) وخطة الفهرس البتومي بالتلميح (Cost 5) ونتيجة الاستعلام 4 ثم حذف الفهرس (`outputs/02_muhammad/B8_bitmap_demo_plan.txt`).}}

## B9 — تحسين الاستعلام اليومي لدفعات قروض عميل محدد

**السؤال الأصلي:**

> يتم بشكل يومي ومتكرر الاستعلام عن دفعات القروض لعميل معين كيف يمكننا تحسين أداء هذا الاستعلام، طباعة خطة التنفيذ قبل وبعد.

**الاستعلام اليومي:** يستخدم متغير ربط `:customer_id` ويعيد دفعات العميل مرتبة `Payment_Date DESC, Payment_ID DESC`:

{{CODEBLOCK:code-b9-q|الاستعلام اليومي لدفعات قروض عميل محدد باستخدام متغير الربط :customer_id}}

```sql
SELECT payment_id, loan_id, payment_date, payment_amount, remaining_balance, payment_status, late_fee
FROM   loan_payment
WHERE  customer_id = :customer_id
ORDER  BY payment_date DESC, payment_id DESC;
```

**الخطة قبل الفهرس الجديد (بعد وجود الفهرس المغطي `IX_LP_OVERDUE_COVER`):** المحسّن لم يختر `TABLE ACCESS FULL`؛ لأن الفهرس `IX_LP_OVERDUE_COVER (Late_Fee, Loan_ID, Customer_ID, Payment_Date)` يحتوي `Customer_ID` في العمود الثالث، استخدم المحسّن `INDEX SKIP SCAN` على ذلك الفهرس ثم `TABLE ACCESS BY INDEX ROWID BATCHED` على `LOAN_PAYMENT` ثم `SORT ORDER BY`، والتكلفة **`Cost = 3`**. هذا ما اختارته القاعدة فعلياً ووثّقناه كما هو؛ ففهرس يبدأ بـ `Late_Fee` لا يخدم شرط العميل والترتيب المطلوب كما يفعل الفهرس المركب الصحيح، كما أن `INDEX SKIP SCAN` يمسح قيماً مميزة كثيرة للعمود الأول (`Late_Fee`) ثم يبحث داخل كل منها عن `Customer_ID`، وهي كلفة تنمو مع نمو البيانات.

**الفهرس المنشأ:**

{{CODEBLOCK:code-b9-idx|الفهرس المركب IX_LOAN_PAYMENT_CUST_DATE: عمود التصفية ثم عمودا الترتيب التنازليان}}

```sql
CREATE INDEX IX_LOAN_PAYMENT_CUST_DATE
  ON LOAN_PAYMENT (Customer_ID, Payment_Date DESC, Payment_ID DESC);
```

- العمود الأول `Customer_ID` يطابق شرط التساوي (`WHERE customer_id = :customer_id`) فيتحول الوصول إلى `INDEX RANGE SCAN` مباشر على دفعات العميل فقط.
- العمودان التاليان `Payment_Date DESC, Payment_ID DESC` يطابقان ترتيب `ORDER BY` تماماً، فيقرأ المحسّن الصفوف من الفهرس بترتيبها المطلوب ويختفي `SORT ORDER BY`.
- قاموس الأعمدة (`USER_IND_COLUMNS`) يعرض العمودين التنازليين بالاسمين الداخليين `SYS_NC00011$` و`SYS_NC00012$` لأنهما تعبيران تنازليان (Function-based)؛ وهذا سلوك طبيعي في Oracle.
- بعد إنشاء الفهرس جُمعت الإحصاءات بـ `DBMS_STATS.GATHER_TABLE_STATS('HOMEWORKU', 'LOAN_PAYMENT', cascade => TRUE)`.
- **لماذا ليس فهرساً مغطياً لكل الأعمدة المختارة؟** لأننا لا نريد تضخيم الفهرس على الإدراج اليومي؛ الفهرس يخدم الشرط والترتيب، ثم يجلب المحسّن بقية الأعمدة من الجدول بـ `TABLE ACCESS BY INDEX ROWID` لعدد صفوف العميل القليل فقط. متغير الربط يسمح بإعادة استخدام الخطة نفسها لكل العملاء دون إعادة تحليل.

**الكود (`sql/05_amjad/13_daily_query_tuning.sql` — متغير الربط وخطة التنفيذ قبل الفهرس، الأسطر 33–52):**

{{CODE:code-b9-before|sql/05_amjad/13_daily_query_tuning.sql|33|52|تعريف متغير الربط :customer_id وخطة التنفيذ قبل إنشاء الفهرس — `sql/05_amjad/13_daily_query_tuning.sql`}}

**الكود (`sql/05_amjad/13_daily_query_tuning.sql` — إنشاء الفهرس وجمع الإحصاءات وخطة التنفيذ بعده، الأسطر 55–92):**

{{CODE:code-b9-after|sql/05_amjad/13_daily_query_tuning.sql|55|92|إنشاء IX_LOAN_PAYMENT_CUST_DATE وجمع الإحصاءات ثم خطة التنفيذ بعد الفهرس — `sql/05_amjad/13_daily_query_tuning.sql`}}

**نتيجة المقارنة الفعلية:**

{{TCAP:tbl-b9|مقارنة خطة التنفيذ قبل وبعد الفهرس IX_LOAN_PAYMENT_CUST_DATE والنتيجة الفعلية.}}
| البند | قبل الفهرس | بعد الفهرس |
|---|---|---|
| الوصول إلى `LOAN_PAYMENT` | `INDEX SKIP SCAN` على `IX_LP_OVERDUE_COVER` ثم `TABLE ACCESS BY INDEX ROWID BATCHED` | `INDEX RANGE SCAN` على `IX_LOAN_PAYMENT_CUST_DATE` ثم `TABLE ACCESS BY INDEX ROWID` |
| الترتيب | `SORT ORDER BY` (فرز إضافي) | **اختفى `SORT ORDER BY`** (الفهرس يوفّر الترتيب) |
| التكلفة (Cost) | **3** | **2** |
| الصفوف المقدَّرة | 4 | 4 |
| الخطة بالتلميح | — | مطابقة (الخطة نفسها بمُعرّف `Plan hash value: 223229176`) |
| نتيجة الاستعلام | العميل 1: 6 دفعات؛ العميل 2: 4 دفعات (من الأحدث إلى الأقدم) | كما هي |

النتيجة الفعلية للاستعلام (`B9_query_output.txt`): العميل 1 أعاد ست دفعات: الدفعتان 6 و5 (القرض 2، 01-AUG-25 و01-JUL-25) ثم الدفعات 4، 3، 2، 1 (القرض 1، 15-MAY-25 حتى 15-FEB-25). والعميل 2 أعاد أربع دفعات: 10، 9، 8، 7 (القرض 3، 10-JUL-25 حتى 10-APR-25). صيانة الفهرس تضيف كلفة صغيرة عند الكتابة (الإدراج/التعديل) مقابل تسريع قراءة يومية متكررة.

{{FIG:fig-b9-before|outputs/05_amjad/B9_explain_before.png|مخرجات B9 — الفهرس الموجود سابقاً (IX_LP_OVERDUE_COVER) وخطة التنفيذ قبل الفهرس: INDEX SKIP SCAN وSORT ORDER BY بتكلفة 3 (`outputs/05_amjad/B9_explain_before.txt`).}}

{{FIG:fig-b9-index|outputs/05_amjad/B9_index_created.png|مخرجات B9 — إنشاء الفهرس IX_LOAN_PAYMENT_CUST_DATE وأعمدته الثلاثة (بما فيها العمودان التنازليان SYS_NC00011$ وSYS_NC00012$) وجمع الإحصاءات (`outputs/05_amjad/B9_index_created.txt`).}}

{{FIG:fig-b9-after|outputs/05_amjad/B9_explain_after.png|مخرجات B9 — خطة التنفيذ بعد الفهرس: INDEX RANGE SCAN على IX_LOAN_PAYMENT_CUST_DATE بتكلفة 2 وبلا SORT ORDER BY، والخطة بالتلميح مطابقة (`outputs/05_amjad/B9_explain_after.txt`).}}

{{FIG:fig-b9-query|outputs/05_amjad/B9_query_output.png|مخرجات B9 — نتائج الاستعلام اليومي للعميل 1 (6 دفعات) والعميل 2 (4 دفعات) مرتبة تنازلياً (`outputs/05_amjad/B9_query_output.txt`).}}

## B10 — تقرير المخاطر والتحصيل والفهرس المغطي

**السؤال الأصلي:**

> تعتمد إدارة المخاطر والتحصيل في البنك على تقرير يومي متكرر لعرض ملخص القروض التي تحتوي على دفعات متأخرة السداد حيث تكون غرامة التأخير أكبر من الصفر، يعرض التقرير البيانات التالية لكل عميل وقرض متأخر: رقم العميل واسمه الكامل، رقم القرض وقيمته الإجمالية، عدد الدفعات المتأخرة، إجمالي غرامات التأخير، وتاريخ آخر دفعة متأخرة، مرتبة تنازلياً حسب إجمالي الغرامات.
>
> المطلوب: (a) كتابة الاستعلام SQL الذي يحقق التقرير المطلوب. (b) استخرج واطبع خطة التنفيذ (EXPLAIN PLAN) للاستعلام قبل إنشاء أي فهارس إضافية، موضحاً سبب ارتفاع التكلفة (Cost) وعمليات القراءة من القرص. (c) تصميم وتنفيذ الفهارس المثلى التي تحقق القراءة الكاملة من الفهرس دون العودة للجداول (Covering Index). (d) استخرج واطبع خطة التنفيذ (EXPLAIN PLAN) للاستعلام بعد بناء الفهارس.

### (a) الاستعلام النهائي

يربط الاستعلام `LOAN_PAYMENT` بالقرض ثم بالعميل، ويصفّي الصفوف التي `Late_Fee > 0` (وهذا هو تعريف الدفعة المتأخرة وفق D6)، ثم يجمع لكل عميل وقرض: عدد الدفعات المتأخرة `COUNT(*)`، وإجمالي الغرامات `SUM(Late_Fee)`، وتاريخ آخر دفعة متأخرة `MAX(Payment_Date)`، ويعرض رقم العميل واسمه الكامل ورقم القرض وقيمته الإجمالية. الترتيب تنازلياً حسب `Total_Late_Fees` مع كسر التعادل بـ `Customer_ID` ثم `Loan_ID` لضمان ترتيب حتمي.

**النتيجة الفعلية على البذرة النظيفة (`B10_query_output.txt`) — ثلاثة صفوف بهذا الترتيب:**

{{TCAP:tbl-b10-result|نتيجة استعلام B10 الفعلية على البذرة النظيفة (3 صفوف مرتبة تنازلياً حسب إجمالي الغرامات).}}
| CUSTOMER_ID | FULL_NAME | LOAN_ID | LOAN_TOTAL | OVERDUE_PAYMENTS_COUNT | TOTAL_LATE_FEES | LAST_OVERDUE_PAYMENT_DATE |
|---:|---|---:|---:|---:|---:|---|
| 2 | Sara Haddad | 3 | 20,000.00 | 3 | **165.00** | 10-JUL-25 (2025-07-10) |
| 3 | Omar Nasser | 4 | 9,000.00 | 2 | **50.00** | 20-NOV-25 (2025-11-20) |
| 1 | Ahmed Khalil | 1 | 12,000.00 | 1 | **25.00** | 15-MAY-25 (2025-05-15) |

عرض التواريخ `10-JUL-25` و`20-NOV-25` و`15-MAY-25` هو تنسيق جلسة SQL*Plus (`NLS_DATE_FORMAT`)، والقيم المخزَّنة هي `2025-07-10` و`2025-11-20` و`2025-05-15` كما يظهر في تحقق البذور. القرض 5 معلّق وبلا دفعات، والقرض 2 دفعاته غير متأخرة (`Late_Fee` فارغة)، لذلك لا يظهران في التقرير.

{{FIG:fig-b10-query|outputs/04_yassin/B10_query_output.png|مخرجات B10 — نتيجة استعلام تقرير المخاطر على البذرة النظيفة: Loan 3 / 165.00، Loan 4 / 50.00، Loan 1 / 25.00 (`outputs/04_yassin/B10_query_output.txt`).}}

**الكود (`sql/04_yassin/11_risk_report.sql` — الاستعلام وخطة التنفيذ قبل الفهرس، الأسطر 45–79):**

{{CODE:code-b10-before|sql/04_yassin/11_risk_report.sql|45|79|استعلام تقرير المخاطر وخطة EXPLAIN PLAN قبل أي فهرس إضافي — `sql/04_yassin/11_risk_report.sql`}}

### (b) خطة التنفيذ قبل الفهرس — ولماذا التكلفة والقراءات مرتفعة؟

الخطة الفعلية قبل إنشاء أي فهرس إضافي (`B10_explain_before.txt`، `Plan hash value: 3046691267`):

- على جدول الدفعات `LOAN_PAYMENT` عملية **`TABLE ACCESS FULL`** بالمرشّح `filter("LP"."LATE_FEE">0)`، وتكلفة هذه الخطوة `Cost = 3` ضمن خطة الجملة الكلية **`Cost = 11`** (الصف 0: `SELECT STATEMENT`، `Rows = 4`، `Bytes = 256`).
- بقية الخطة: `HASH GROUP BY` لتجميع الغرامات وعدد الدفعات، ثم `VIEW VW_GBC_10` (عرض التجميع)، ثم `SORT JOIN` و`MERGE JOIN` مع `LOAN` (قراءة `PK_LOAN` بـ `INDEX FULL SCAN` ثم `TABLE ACCESS BY INDEX ROWID` على `LOAN`)، ثم `HASH JOIN` مع `CUSTOMER` (`TABLE ACCESS FULL` على جدول العملاء الصغير)، وأخيراً `SORT ORDER BY` للترتيب النهائي بحسب إجمالي الغرامات. الخطة موسومة بأنها **adaptive plan**.
- **سبب ارتفاع التكلفة والقراءات من القرص:** لا يوجد أي فهرس يخدم شرط التصفية `Late_Fee > 0` ولا يغطي الأعمدة التي يحتاجها التقرير من `LOAN_PAYMENT` (`Late_Fee`، `Loan_ID`، `Customer_ID`، `Payment_Date`)، فيُضطر المحسّن إلى **مسح الجدول كاملاً** وقراءة جميع كتلـه (`TABLE ACCESS FULL`) ثم فحص كل صف ليطبّق شرط الغرامة الموجبة. التكلفة والقراءات الفيزيائية تتناسب حينها مع **حجم جدول الدفعات كاملاً** (وهو الجدول الذي ينمو يومياً مع كل دفعة قرض جديدة) وليس مع عدد الدفعات المتأخرة القليلة المطلوبة في التقرير. أما على بيانات البذور الحالية (12 دفعة فقط) فالتكلفة المطلقة صغيرة جداً (`Cost = 11`، `LOAN_PAYMENT` في كتلة واحدة تقريباً) وهذا أمر صادق يجب ذكره: المشكلة تظهر تدريجياً مع نمو الجدول، حيث يتحول الفرق بين مسح كل الكتل وبين قراءة نطاق صغير من فهرس مغطٍّ إلى فرق كبير في زمن الاستجابة وضغط الإدخال/الإخراج.

{{FIG:fig-b10-before|outputs/04_yassin/B10_explain_before.png|مخرجات B10 — خطة التنفيذ قبل الفهرس: TABLE ACCESS FULL على LOAN_PAYMENT (filter LATE_FEE>0) والخطة الكلية Cost 11، وملاحظة محاولة DISPLAY_CURSOR (`outputs/04_yassin/B10_explain_before.txt`).}}

### (c) الفهرس المغطي `IX_LP_OVERDUE_COVER`

{{CODEBLOCK:code-b10-idx|الفهرس المغطي IX_LP_OVERDUE_COVER على LOAN_PAYMENT (Late_Fee, Loan_ID, Customer_ID, Payment_Date)}}

```sql
CREATE INDEX IX_LP_OVERDUE_COVER
  ON LOAN_PAYMENT (Late_Fee, Loan_ID, Customer_ID, Payment_Date);
```

**لماذا هذا التصميم؟**
- `Late_Fee > 0` هو شرط التصفية الانتقائي؛ وجعل `Late_Fee` **العمود الأول** في الفهرس يتيح `INDEX RANGE SCAN` على المدخلات الموجبة فقط بدلاً من مسح الجدول أو مسح الفهرس كاملاً.
- الأعمدة الثلاثة الباقية (`Loan_ID`، `Customer_ID`، `Payment_Date`) هي كل ما يحتاجه الاستعلام من جدول `LOAN_PAYMENT` (للربط مع `LOAN`، للتجميع حسب العميل، ولحساب `MAX(Payment_Date)`). لذلك يستطيع Oracle قراءة الإجابة كاملة من الفهرس **دون `TABLE ACCESS BY INDEX ROWID` على `LOAN_PAYMENT`**، وهذا هو معنى **الفهرس المغطي (Covering Index)**.
- الربط مع `LOAN` و`CUSTOMER` يكمل من الجدولين الأبويين الصغيرين عبر مفاتيحهما الأساسية؛ فأسماء العملاء وقيمة القرض الإجمالية تأتي من `CUSTOMER` و`LOAN` وليست مطلوبة في الفهرس المغطي.
- بعد إنشاء الفهرس جُمعت الإحصاءات بـ `DBMS_STATS.GATHER_TABLE_STATS('HOMEWORKU', 'LOAN_PAYMENT', cascade => TRUE)` ليعرف المحسّن توزيع القيم (خاصة وجود قيم `Late_Fee` سالبة/فارغة/موجبة) قبل اتخاذ القرار.

**الكود (`sql/04_yassin/11_risk_report.sql` — إنشاء الفهرس المغطي وجمع الإحصاءات وخطة التنفيذ بعده، الأسطر 100–135):**

{{CODE:code-b10-after|sql/04_yassin/11_risk_report.sql|100|135|إنشاء IX_LP_OVERDUE_COVER وجمع الإحصاءات وخطة EXPLAIN PLAN بعد الفهرس مع الخطة بالتلميح — `sql/04_yassin/11_risk_report.sql`}}

**تفاصيل إنشاء الفهرس الفعلية (`B10_index_created.txt`):** أُنشئ الفهرس بنجاح وأعمدته بالترتيب: `LATE_FEE` (1، تصاعدي)، `LOAN_ID` (2)، `CUSTOMER_ID` (3)، `PAYMENT_DATE` (4)، ثم جمعت الإحصاءات لجدول `LOAN_PAYMENT` وفهارسه.

{{FIG:fig-b10-index|outputs/04_yassin/B10_index_created.png|مخرجات B10 — إنشاء الفهرس المغطي IX_LP_OVERDUE_COVER بأعمدته الأربعة وجمع الإحصاءات (`outputs/04_yassin/B10_index_created.txt`).}}

### (d) خطة التنفيذ بعد الفهرس والمقارنة

الخطة الفعلية بعد الفهرس (`B10_explain_after.txt`، `Plan hash value: 2107132589`):

- تغيّرت العملية على `LOAN_PAYMENT` من `TABLE ACCESS FULL` إلى **`INDEX RANGE SCAN` على `IX_LP_OVERDUE_COVER`** بشرط الوصول `access("LP"."LATE_FEE">0 AND "LP"."LATE_FEE" IS NOT NULL)`، و**اختفى أي وصول مباشر إلى جدول `LOAN_PAYMENT`** (لا يوجد `TABLE ACCESS BY INDEX ROWID` على `LOAN_PAYMENT` في الخطة بعد الفهرس)؛ أي أن الفهرس غطّى كل الأعمدة المطلوبة من جدول الدفعات.
- **اختار المحسّن الفهرس المغطي تلقائياً دون أي تلميح**، وانخفضت تكلفة الجملة الكلية من **11 إلى 9** (خطوة الفهرس `Cost = 1` بدل `Cost = 3` للمسح الكامل). بقيت بقية الخطة مماثلة (تجميع ثم ربط مع `LOAN` و`CUSTOMER` ثم فرز نهائي)، والخطة ما زالت adaptive plan.
- الخطة مع التلميح `/*+ INDEX(lp IX_LP_OVERDUE_COVER) */` أعطت النتيجة نفسها تماماً (`Plan hash value: 2107132589`) وهذا دليل إضافي أن الفهرس المغطي هو المسار الأمثل الذي اختاره المحسّن أصلاً.
- النتيجة الفعلية للاستعلام بعد الفهرس لم تتغير: الصفوف الثلاثة نفسها بالترتيب نفسه، وهذا متوقع لأن الفهرس يغيّر مسار القراءة لا النتيجة.

{{TCAP:tbl-b10|مقارنة خطة B10 قبل الفهرس المغطي وبعده (القيم الفعلية من B10_explain_before.txt وB10_explain_after.txt).}}
| البند | قبل `IX_LP_OVERDUE_COVER` | بعد `IX_LP_OVERDUE_COVER` |
|---|---|---|
| العملية على `LOAN_PAYMENT` | `TABLE ACCESS FULL` | `INDEX RANGE SCAN` على `IX_LP_OVERDUE_COVER` |
| المرشّح / الوصول | `filter("LP"."LATE_FEE">0)` | `access("LP"."LATE_FEE">0 AND "LP"."LATE_FEE" IS NOT NULL)` |
| العودة إلى جدول الدفعات | نعم (مسح الجدول كاملاً) | **لا** — لا `TABLE ACCESS` على `LOAN_PAYMENT` (فهرس مغطٍّ) |
| تكلفة خطوة `LOAN_PAYMENT` | 3 | 1 |
| تكلفة الجملة الكلية (Cost) | **11** (28% CPU) | **9** (34% CPU) |
| الصفوف / البايتات المقدَّرة | 4 صفوف / 256 بايت (الخطة: `LOAN_PAYMENT` 6 صفوف) | 4 صفوف / 256 بايت (الخطة: `LOAN_PAYMENT` 6 صفوف) |
| اختيار المحسّن | مسح كامل | الفهرس المغطي **بدون تلميح** |
| الخطة بالتلميح | — | مطابقة تماماً (`Plan hash value: 2107132589`) |
| إحصاءات التشغيل `DISPLAY_CURSOR` | غير متاحة — `User has no SELECT privilege on V$SESSION` | غير متاحة — الرسالة نفسها |

**ملاحظة صريحة حول إحصاءات التشغيل:** حاول السكربت الحصول على إحصاءات تنفيذ فعلية (Consistent Gets / Disk Reads) بعد `ALTER SESSION SET STATISTICS_LEVEL = ALL` وباستخدام التلميح `/*+ GATHER_PLAN_STATISTICS */` ثم `DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST')`، لكن Oracle أعاد الرسالة **`User has no SELECT privilege on V$SESSION`** لأن المستخدم `HOMEWORKU` لا يملك صلاحية القراءة على `V$SESSION` (وهي صلاحية لم تُمنح حفاظاً على مبدأ أقل صلاحية). لذلك اعتمد التقرير على `EXPLAIN PLAN` فقط (التكلفة والعمليات والمرشّحات)، ولم تُختلق أرقام Consistent Gets أو Disk Reads. الرسالة ظاهرة بوضوح في نهاية كل من {{REF:fig-b10-before}} و{{REF:fig-b10-after}}.

{{FIG:fig-b10-after|outputs/04_yassin/B10_explain_after.png|مخرجات B10 — خطة التنفيذ بعد الفهرس المغطي: INDEX RANGE SCAN على IX_LP_OVERDUE_COVER بلا TABLE ACCESS على LOAN_PAYMENT، Cost 9، والخطة بالتلميح مطابقة، ورسالة DISPLAY_CURSOR (`outputs/04_yassin/B10_explain_after.txt`).}}

