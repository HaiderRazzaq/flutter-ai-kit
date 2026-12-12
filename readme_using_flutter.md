# دليل التطبيق العملي السريع — بناء تطبيق Flutter خطوة بخطوة

هذا الدليل مخصّص للتطبيق العملي المباشر: كيف تبدأ من الصفر، تنشئ تطبيق **Android** (أو متعدد المنصات)، تثبّت **Flutter AI Kit**، تضيف مرجع التصميم (**UI Reference**)، تربطه بباك إند **Laravel** (أو أي API خارجي)، وتبني الشاشات وتشغّلها على المحاكي أو هاتفك الحقيقي.

> للمرجع التفصيلي الكامل لقواعد الحزمة وهندستها راجع [README.md](./README.md).

---

## مسار العمل باختصار

```text
1. flutter create          ← إنشاء مشروع Flutter نظيف
2. install.sh + git commit ← تثبيت الحزمة وحفظ نقطة البداية
3. docs/ui/                ← (اختياري) وضع صور التصميم ونظام الألوان
4. /setup-project          ← تثبيت الحزم وبناء النواة والحراس و config/*.json
5. /import-api             ← تحويل وثائق الـ API أو مشروع Laravel إلى عقد موثّق
6. /plan-feature           ← تخطيط الشاشة/الميزة ومراجعتها
7. /implement              ← التنفيذ والاختبار ورفع الإصدار تلقائيًا
8. flutter run             ← التشغيل مع --dart-define-from-file=config/dev.json
```

---

## الخطوة 1: إنشاء مشروع Flutter جديد

افتح الطرفية (**Git Bash** أو **PowerShell**) **خارج** مجلد الحزمة (مثلاً في مجلد مشاريعك أو على سطح المكتب):

### أ. إذا كنت تستهدف Android فقط (الأخف والأسرع للتجربة)
```bash
cd /c/Users/Haider/Desktop
flutter create --platforms android --org com.haider shop_app
```
> اختيار `--platforms android` يمنع إنشاء مجلد `web/` أو منصات سطح المكتب غير المطلوبة، فيكون المشروع خفيفًا وسريع البناء.

### ب. إذا كنت تستهدف عدة منصات
```bash
flutter create --platforms android,ios,windows --org com.haider shop_app
```
* اسم المشروع (`shop_app`) يجب أن يكون بصيغة `snake_case` بالحروف الإنجليزية الصغيرة.
* غيّر `com.haider` إلى معرّف مؤسستك أو نطاقك العكسي (`Application ID`).

---

## الخطوة 2: تثبيت الحزمة وتهيئة Git

أوامر الحزمة (`/setup-project` و`/api-sync` و`/upgrade-kit`) تعتمد على **Git** لعرض الفروق وحمايتك بنقاط رجوع آمنة. من **Git Bash** شغّل:

```bash
# 1. تثبيت ملفات الحزمة داخل المشروع الجديد
bash /c/Users/Haider/Desktop/flutter-ai-kit/install.sh /c/Users/Haider/Desktop/shop_app

# 2. تهيئة مستودع Git وحفظ أول Commit نظيف
cd /c/Users/Haider/Desktop/shop_app
git init
git add -A
git commit -m "chore: flutter create + AI kit"
```

> إذا استنسخت الحزمة في مسار آخر، استبدل `/c/Users/Haider/Desktop/flutter-ai-kit` بمسارها لديك.

---

## الخطوة 3: وضع مرجع التصميم والواجهات (UI Reference) — اختياري

إذا كان لديك صور شاشات، أو تصميمات من Figma، أو ملف ألوان وخطوط تريد أن يلتزم به الـ AI:

1. **لا تضع أي ملف خاص بمشروعك** داخل `.ai/standards/` أو `.ai/templates/` (لأن تحديث الحزمة بـ `--update` يستبدلها).
2. أنشئ مجلد **`docs/ui/`** في جذر مشروعك (بجانب `docs/api/` لاحقًا):
   ```text
   shop_app/
   └── docs/
       └── ui/
           ├── design.md          ← الألوان، الخطوط، الحواف، أو رابط Figma
           └── screens/           ← صور الشاشات المرجعية
               ├── login.png
               ├── home.png
               └── product_details.png
   ```
3. بعد إعداد المشروع، أضف هذا السطر في **`.ai/PROJECT.md` (القسم `§9`)** ليقرأه الـ AI تلقائيًا في كل جلسة:
   ```markdown
   - UI Reference: follow `docs/ui/design.md` and match the reference screens in `docs/ui/screens/` for all UI tasks.
   ```

---

## الخطوة 4: تجهيز المشروع بأمر `/setup-project`

افتح مجلد المشروع الجديد (`shop_app`) كمشروع مستقل داخل أداة الذكاء الاصطناعي الخاصة بك:

### أ. في Claude Code

**الحالة 1 — لديك باك إند مبني بـ Laravel React AI Kit:**
```text
/setup-project متجر إلكتروني، منصة أندرويد فقط، اللغات ar وen (الافتراضية ar)، وحدات auth وsentry، مصدر الـ API مشروع Laravel في C:/Users/Haider/Desktop/shop-backend
```
*(تأكد أولًا أنك فعّلت الـ API داخل مشروع Laravel بالأمر `/api` حتى يكون `routes/api.php` موجودًا).*

**الحالة 2 — لديك ملف OpenAPI أو Postman Collection:**
```text
/setup-project تطبيق التوصيل، منصة أندرويد، اللغات ar وen، وحدة auth، مصدر الـ API في C:/path/to/openapi.yaml
```

**الحالة 3 — تجربة سريعة على API عام جاهز بدون باك إند خاص:**
```text
/setup-project تطبيق تجريبي، منصة أندرويد فقط، اللغات ar وen، بدون وحدة مصادقة، غلاف الرد none، الدومين jsonplaceholder.typicode.com ببروتوكول https
```

### ب. في Antigravity أو Cursor أو Codex
هذه الأدوات تقرأ `AGENTS.md` تلقائيًا. لتشغيل الإعداد اكتب في المحادثة:
```text
نفّذ المهمة في .ai/prompts/08-setup-project.md بالمدخل التالي:
متجر إلكتروني، منصة أندرويد فقط، اللغات ar وen (الافتراضية ar)، وحدة auth، مصدر الـ API مشروع Laravel في C:/Users/Haider/Desktop/shop-backend
```

### ماذا سيحدث؟
1. يكتشف الـ AI إصدارات Flutter وDart والمنصات الموجودة.
2. يسألك سؤالًا مجمّعًا واحدًا عن أي معلومة ناقصة (الدومين لكل بيئة، الوحدات المطلوبة، إنشاء `.vscode/launch.json`...).
3. يعرض لك **خطة الإعداد كاملة ويتوقف ⏸** بانتظار موافقتك.
4. بعد كتابة **`موافق`**:
   * يثبّت الحزم الإلزامية (`flutter_riverpod`, `go_router`, `dio`, `freezed`, `json_serializable`, `intl`...) عبر `flutter pub add`.
   * يبني النواة المشتركة (`lib/core/**`, `lib/app/**`) والحراس المعمارية (`test/core/guards/**`) وأداة قفل العقد (`tool/contract_lock.dart`).
   * ينشئ ملفات الإعداد `config/dev.json` و`staging.json` و`prod.json` وأمثلتها.
   * يولّد ملفات الترجمة (`flutter gen-l10n`) وكود Riverpod/Freezed (`build_runner`).
   * يشغّل `flutter analyze` و`flutter test` ويتأكد أن كل الفحوص خضراء.
   * إذا مرّرت له مصدر API، ينتقل تلقائيًا لاستيراد العقد (`/import-api`).

بعد انتهاء الإعداد، احفظ نقطة رجوع نظيفة:
```bash
git add -A && git commit -m "chore: complete project setup"
```

---

## الخطوة 5: ربط تطبيق Android بباك إند Laravel يعمل محليًا

عند تطوير تطبيق Android مع باك إند Laravel يعمل على جهازك (`php artisan serve`)، انتبه لإعداد `config/dev.json`:

### 1. التشغيل على محاكي Android (Emulator)
داخل المحاكي، الكلمة `localhost` تشير إلى نظام الأندرويد داخل المحاكي نفسه لا إلى جهاز الكمبيوتر. للوصول إلى خادم جهازك استخدم العنوان الخاص **`10.0.2.2`**:

```json
{
  "FLAVOR": "dev",
  "APP_SCHEME": "http",
  "APP_DOMAIN": "10.0.2.2:8000",
  "SENTRY_DSN": "",
  "CERT_PINS": ""
}
```
وشغّل لارافل كالمعتاد:
```bash
php artisan serve --port=8000
```

### 2. التشغيل على هاتف Android حقيقي (عبر USB أو Wi-Fi)
تأكد أن الهاتف والكمبيوتر على **نفس شبكة الـ Wi-Fi**:
1. اعرف عنوان IP المحلي لجهازك (من `ipconfig` على Windows، مثل `192.168.1.15`).
2. شغّل لارافل ليستمع على الشبكة المحلية:
   ```bash
   php artisan serve --host=0.0.0.0 --port=8000
   ```
3. في `config/dev.json` ضع:
   ```json
   "APP_SCHEME": "http",
   "APP_DOMAIN": "192.168.1.15:8000"
   ```

### 3. ملاحظة اتصال `http` غير المشفّر (Cleartext) في التطوير
النسخ الحديثة من Android تمنع اتصالات `http://` افتراضيًا. للتطوير المحلي فقط (`dev`)، اطلب من الـ AI إضافة استثناء `network_security_config` محصور بعناوين التطوير (`10.0.2.2` وIP الشبكة المحلية) أو `android:usesCleartextTraffic="true"` في ملف `debug/AndroidManifest.xml` فقط (وليس في `main/AndroidManifest.xml` الخاص بالإنتاج).

---

## الخطوة 6: استيراد ومزامنة عقد الـ API

إذا لم تستورد الـ API أثناء `/setup-project`، استورده الآن قبل بناء أي شاشة:

```text
/import-api C:/Users/Haider/Desktop/shop-backend
```
*(أو مسار ملف `openapi.yaml`، أو ملف `collection.json` من Postman، أو نص وثائق ملصوق).*

1. يكتب الـ AI العقد في `docs/api/contract.yaml` ويعرض **تقرير مراجعة العقد** (جميع الـ endpoints، الغلاف المكتشف، الحقول المستنتجة `x-inferred`، وأي أسئلة مفتوحة) ثم **يتوقف ⏸**.
2. بعد تأكيدك يولّد ملف القفل `docs/api/contract.lock.json`.
3. لاحقًا، كلما عدّلت الـ API في الباك إند، شغّل فقط:
   ```text
   /api-sync C:/Users/Haider/Desktop/shop-backend
   ```
   سيكشف الـ AI تلقائيًا ما تغيّر في الـ API ويحدّد الشاشات والملفات المتأثرة قبل تعديل أي كود!

---

## الخطوة 7: تشغيل التطبيق وبناء ملف APK

التطبيق يقرأ الدومين والبيئة من ملفات `config/*.json` حصريًا، لذلك **مرّر دائمًا `--dart-define-from-file`**:

### 1. التشغيل المباشر على المحاكي أو الهاتف
```bash
# عرض الأجهزة والمحاكيات المتصلة
flutter devices

# تشغيل التطبيق بإعدادات التطوير
flutter run --dart-define-from-file=config/dev.json
```
> إذا وافقت على إنشاء `.vscode/launch.json` أثناء `/setup-project`، يمكنك الضغط على **Run / F5** في VS Code مباشرةً دون كتابة الأمر في الطرفية.

### 2. بناء ملف APK للتجربة أو الإنتاج
```bash
# نسخة تجريبية (Debug APK) على بيئة التطوير
flutter build apk --debug --dart-define-from-file=config/dev.json

# نسخة إنتاج نهائية (Release APK) على دومين الإنتاج الفعلي في config/prod.json
flutter build apk --release --dart-define-from-file=config/prod.json

# نسخة متجر Google Play (App Bundle)
flutter build appbundle --release --dart-define-from-file=config/prod.json
```

---

## الخطوة 8: دورة بناء الشاشات والميزات اليومية

بعد تجهيز النواة والعقد، يصبح تطوير التطبيق كله عبر هذه الدورة المنظّمة:

### 1. التخطيط للميزة (`/plan-feature`)
```text
/plan-feature شاشة تسجيل الدخول والمصادقة الثنائية وفق التصميم في docs/ui/screens/login.png
```
* يتحقق الـ AI من وجود الـ endpoints في `docs/api/contract.yaml` (لا يخمّن أبدًا).
* يكتب خطة واضحة (الملفات حسب الطبقات `data` / `domain` / `presentation`، الحالات الأربع: تحميل / خطأ / فراغ / بيانات، مفاتيح الترجمة `ar` و`en`، والاختبارات) ويتوقف ⏸ لموافقتك.

### 2. تنفيذ الخطة (`/implement`)
```text
/implement موافق
```
*(أو: `/implement موافق، لكن اجعل زر الدخول في الأسفل واخفِ خيار التسجيل الذاتي`).*
* يبني الكود من الداخل للخارج، يشغّل `build_runner` و`gen-l10n` و`flutter analyze` و`flutter test` (بما فيها الحراس المعمارية)، يرفع إصدار التطبيق في `pubspec.yaml` ويسجّله في `CHANGELOG.md`، ويعطيك تقرير التسليم بالنتائج الفعلية.

### 3. إصلاح خطأ (`/fix-bug`) أو مراجعة الكود (`/review-code`)
```text
/fix-bug عند السحب للتحديث في شاشة المنتجات مع انقطاع الإنترنت تختفي القائمة السابقة بدل إظهار رسالة خطأ
```
```text
/review-code
```

---

## ملخص سريع لأهم الأوامر (Cheat Sheet)

| الهدف | الأمر |
|---|---|
| تجهيز مشروع جديد أول مرة | `/setup-project <وصف المشروع ومصدر الـ API>` |
| استيراد وثائق الـ API لأول مرة | `/import-api <مسار Laravel أو ملف/رابط الوثائق>` |
| مزامنة التطبيق بعد تعديل الـ API | `/api-sync <المصدر المحدّث>` |
| تخطيط ميزة أو شاشة جديدة | `/plan-feature <وصف الميزة + مسار صورة UI إن وُجد>` |
| تنفيذ الخطة الموافق عليها | `/implement موافق` |
| إصلاح خطأ مع اختبار يثبته | `/fix-bug <وصف المشكلة وخطواتها>` |
| مراجعة التعديلات قبل الـ Commit | `/review-code` |
| تشغيل التطبيق أثناء التطوير | `flutter run --dart-define-from-file=config/dev.json` |
| فحص الكود والحراس المعمارية | `flutter analyze && flutter test` |
| تحديث الحزمة في مشروعك مستقبلاً | `bash /path/to/flutter-ai-kit/install.sh . --update` ثم `/upgrade-kit` |
