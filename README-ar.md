<p align="center">
  <img src="Assets/banner.png" alt="MeshalBox — ثبّت برامجك كلها دفعة واحدة" width="100%">
</p>

<p align="center">
  <a href="#quick-start"><img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?style=flat-square&logo=windows&logoColor=white" alt="Windows 10 | 11"></a>
  <img src="https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=flat-square&logo=powershell&logoColor=white" alt="PowerShell 5.1+">
  <img src="https://img.shields.io/badge/Powered%20by-WinGet-E8455F?style=flat-square" alt="Powered by WinGet">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-22C55E?style=flat-square" alt="MIT License"></a>
</p>

<p align="center">
  <a href="README.md">English</a> · <b>العربية</b>
</p>

---

<div dir="rtl">

**MeshalBox** برنامج مجاني لويندوز يجهّز جهازك بسرعة. اختر البرامج التي تريدها من كتالوج منظّم وواضح، ثم اضغط **تثبيت**، ويثبّتها MeshalBox كلها واحدًا تلو الآخر من مصادرها الرسمية. الواجهة بالعربية والإنجليزية بالكامل، وتنقلب في العربية من اليمين إلى اليسار.

<a id="contents"></a>

## <img src="Assets/icons/contents.svg" width="24" height="24" alt=""> المحتويات

- [لقطة شاشة](#screenshot)
- [البدء السريع](#quick-start)
- [المميزات](#features)
- [البروفايلات](#profiles)
- [اختصارات لوحة المفاتيح](#keyboard-shortcuts)
- [المتطلبات](#requirements)
- [طرق أخرى للتشغيل](#other-ways-to-run)
- [أين يحفظ MeshalBox ملفاته](#where-meshalbox-keeps-its-files)
- [هيكل المشروع](#project-structure)
- [إضافة برنامج أو تعديله](#adding-or-fixing-an-app)
- [أسئلة شائعة](#faq)
- [الرخصة](#license)

<a id="screenshot"></a>

## <img src="Assets/icons/screenshot.svg" width="24" height="24" alt=""> لقطة شاشة

</div>

<p align="center">
  <a href="Assets/screenshot.png"><img src="Assets/screenshot.png" alt="نافذة MeshalBox الرئيسية: بطاقات البرامج مرتبة حسب الأقسام" width="100%"></a>
  <br><sub>اضغط على الصورة لعرضها بالحجم الكامل.</sub>
</p>

<div dir="rtl">

<a id="quick-start"></a>

## <img src="Assets/icons/quick-start.svg" width="24" height="24" alt=""> البدء السريع

افتح **PowerShell** ونفّذ:

</div>

```powershell
irm https://raw.githubusercontent.com/iMeshall/MeshalBox/main/Scripts/install.ps1 | iex
```

<div dir="rtl">

وافق على نافذة صلاحيات ويندوز (UAC)، وسيفتح MeshalBox. هذا كل شيء.

يتحقق المُشغّل من GitHub عند كل تشغيل، وينزّل النسخة الجديدة فقط إذا تغيّر شيء، ثم يفتح MeshalBox بصلاحيات المدير. لا يُثبَّت أي شيء آخر على جهازك.

> [!TIP]
> تريد أن ترى ما ستشغّله أولًا؟ المُشغّل سكربت قصير وواضح: [`Scripts/install.ps1`](Scripts/install.ps1).

<a id="features"></a>

## <img src="Assets/icons/features.svg" width="24" height="24" alt=""> المميزات

**ابحث وثبّت**
- **أكثر من 17,000 برنامج.** كتالوج مختار يضم أكثر من 600 برنامج معروف مع شعاراتها ووصف مختصر لكل منها، إضافة إلى البحث في كل ما يوفره WinGet.
- **تثبيت دفعة واحدة.** حدّد ما تشاء من البرامج وثبّتها كلها بضغطة واحدة، مع عرض التقدم لكل برنامج وللقائمة كاملة.
- **أقسام واضحة.** المتصفحات، الألعاب، المحاكيات، الملحقات، التواصل، الوسائط، البرمجة، الأدوات، فحص الأداء، الأمان، الإنتاجية، التصميم، السحابة، المكتبات، مايكروسوفت، استضافة ذاتية، وتطبيقات المتجر.
- **بحث فوري.** اضغط `Ctrl + K` وابدأ الكتابة.

**حافظ على جهازك**
- **كشف البرامج المثبّتة.** يعرض لك MeshalBox البرامج الموجودة على جهازك، ولها قسم خاص باسم «المثبّتة». أعد الفحص في أي وقت بـ `F5`.
- **تحديث الكل.** حدّث كل برامجك المثبّتة بضغطة واحدة.
- **إزالة مع تنظيف عميق.** احذف البرامج بنفس السهولة. اختر **Uninstall + deep clean** وسيبحث MeshalBox أيضًا عمّا تركه البرنامج خلفه: المجلدات ومفاتيح السجل وعناصر بدء التشغيل والمهام المجدولة. تراجع القائمة قبل حذف أي شيء، والملفات الشخصية مثل المستندات وحفظ الألعاب تبقى غير محددة.
- **قابل للتراجع.** المجلدات المحذوفة تذهب إلى سلة المحذوفات، ومفاتيح السجل تُحفظ في نسخة احتياطية أولًا. واختصارات البرنامج المحذوف وعناصر تشغيله مع ويندوز تُنظَّف تلقائيًا.

**مصمم لجهازك**
- **كشف الأجهزة.** يتعرّف على الماوس والكيبورد والسماعة وبقية ملحقاتك، ويقترح لها برامجها الرسمية.
- **البروفايلات.** ضغطة واحدة تحدد لك مجموعة جاهزة من البرامج للاعبين وصنّاع المحتوى والمبرمجين وغيرهم ([التفاصيل بالأسفل](#profiles)).
- **تطبيقات متجر مايكروسوفت.** تُثبَّت مثل أي برنامج آخر، دون الحاجة لفتح المتجر.
- **محاكيات جاهزة للإعداد.** RPCS3 (PS3) وVita3K (PS Vita) يُنزَّل معهما برنامج النظام الرسمي (Firmware) مباشرة من موقع PlayStation. وPCSX2 وDuckStation وePSXe وxemu ينشئ لها مجلدًا على سطح المكتب فيه شرح خطوة بخطوة لإضافة ملف BIOS. ملفات BIOS محمية بحقوق النشر، لذلك لا يُنزّلها MeshalBox أبدًا.

**على طريقتك**
- **العربية والإنجليزية.** بدّل بينهما في أي وقت، وتنقلب الواجهة كاملة من اليمين إلى اليسار في العربية.
- **الثيمات.** وضع داكن وفاتح مع 10 لوحات ألوان: Classic Black وSteel وDark Frost وMidnight Navy وCyber Violet وBlack & Red وEmerald وRoyal Gold وMocha وOcean Teal.
- **عرض شبكة أو قائمة.** اختر الشكل الذي يناسبك.
- **حفظ التحديد وتحميله.** صدّر قائمة برامجك إلى ملف واستوردها على جهاز آخر (`Ctrl + S` / `Ctrl + O`).
- **سريع وسلس.** يفتح في حوالي ثانيتين، مع حركات قصيرة تتوقف تلقائيًا إذا كانت حركات ويندوز مطفأة.

<a id="profiles"></a>

## <img src="Assets/icons/profiles.svg" width="24" height="24" alt=""> البروفايلات

البروفايل **يحدد** لك البرامج فقط. لا يُثبَّت شيء حتى تضغط **تثبيت**، فتستطيع إضافة برامج أو إزالتها قبل ذلك. والبرامج الموجودة أصلًا على جهازك لا تُحدَّد.

| البروفايل | ما يحدده |
|---|---|
| **قيمر** | بريف ووينرار وستيم وديسكورد وبرنامج كرت الشاشة والـ Runtimes التي تحتاجها الألعاب، وبرامج ماوسك وكيبوردك وسماعتك |
| **ستريمر وصانع محتوى** | OBS ومازج صوت وشات تويتش وتصوير الشاشة ومونتاج الفيديو |
| **مبرمج** | VS Code وGit وGitHub Desktop وNode.js وPython وWindows Terminal وPowerShell 7 وPostman |
| **أساسيات الجهاز الجديد** | 7-Zip وVLC وEverything وPowerToys والـ Runtimes الشائعة |
| **فحص صحة الجهاز** | معلومات القطع والحرارة وصحة القرص وسرعته واختبار ضغط وقياس سرعة الإنترنت |
| **طالب ومكتب** | المستندات وملفات PDF والملاحظات والدروس والاجتماعات أونلاين والتخزين السحابي والترجمة |
| **مصمم** | تعديل الصور والرسم والتصميم المتجهي والـ 3D ومونتاج الفيديو |

<a id="keyboard-shortcuts"></a>

## <img src="Assets/icons/shortcuts.svg" width="24" height="24" alt=""> اختصارات لوحة المفاتيح

| المفاتيح | الوظيفة |
|---|---|
| `Ctrl + K` أو `Ctrl + F` | بحث |
| `Esc` | مسح البحث |
| `F5` | إعادة فحص البرامج المثبّتة |
| `Ctrl + S` | تصدير التحديد |
| `Ctrl + O` | استيراد تحديد |

<a id="requirements"></a>

## <img src="Assets/icons/requirements.svg" width="24" height="24" alt=""> المتطلبات

- ويندوز 10 أو ويندوز 11
- Windows PowerShell 5.1 (موجود في ويندوز) أو PowerShell 7
- WinGet، وهو موجود في ويندوز الحديث. إذا لم يكن موجودًا، ثبّت **App Installer** من متجر مايكروسوفت.
- اتصال بالإنترنت

<a id="other-ways-to-run"></a>

## <img src="Assets/icons/run.svg" width="24" height="24" alt=""> طرق أخرى للتشغيل

**من نسخة محمّلة**

1. نزّل المستودع (**Code ← Download ZIP**) وفك الضغط عنه.
2. أبقِ ترتيب المجلدات كما هو (`MeshalBox.ps1` بجانب مجلد `Data`).
3. اضغط بالزر الأيمن على `MeshalBox.ps1` ثم **Run with PowerShell**، أو نفّذ:

</div>

```powershell
powershell -ExecutionPolicy Bypass -File .\MeshalBox.ps1
```

<div dir="rtl">

**الخيارات**

| الخيار | ماذا يفعل |
|---|---|
| `-Language en` / `ar` | يفتح بالإنجليزية أو العربية. الافتراضي `auto` يستخدم آخر اختيار لك، ثم لغة ويندوز. |
| `-NoElevate` | لا يطلب صلاحيات المدير. |
| `-NoUpdateCheck` | يتخطى البحث عن نسخة أحدث. |
| `-AppsFile <path>` | يستخدم ملف كتالوج آخر. |

</div>

```powershell
powershell -ExecutionPolicy Bypass -File .\MeshalBox.ps1 -Language ar
```

<div dir="rtl">

<a id="where-meshalbox-keeps-its-files"></a>

## <img src="Assets/icons/files.svg" width="24" height="24" alt=""> أين يحفظ MeshalBox ملفاته

| المجلد | ماذا يحتوي |
|---|---|
| `%LOCALAPPDATA%\MeshalBox` | البرنامج المحمّل (عند التشغيل بالأمر الواحد) وملفات مؤقتة تسرّع فتحه، مثل الشعارات |
| `%APPDATA%\MeshalBox` | إعداداتك (اللغة والثيم وطريقة العرض) وملف السجل `meshalbox.log`، ونسخ السجل الاحتياطية من التنظيف العميق في `Backups` (تُحفظ 30 يومًا) |

لإزالة MeshalBox بالكامل، أغلقه واحذف المجلدين. البرامج التي ثبّتها به تبقى على جهازك.

<a id="project-structure"></a>

## <img src="Assets/icons/structure.svg" width="24" height="24" alt=""> هيكل المشروع

</div>

```
MeshalBox/
├── MeshalBox.ps1           # البرنامج
├── Scripts/
│   └── install.ps1         # مُشغّل الأمر الواحد
├── Data/
│   ├── applications.json   # كتالوج البرامج
│   ├── profiles.json       # البروفايلات
│   └── vendors.json        # الملحقات وبرامجها (كشف الأجهزة)
├── logos/                  # شعارات البرامج بأسماء معرّفاتها
├── Assets/                 # أيقونة البرنامج وصور README
├── README.md
├── README-ar.md
└── LICENSE
```

<div dir="rtl">

<a id="adding-or-fixing-an-app"></a>

## <img src="Assets/icons/add-app.svg" width="24" height="24" alt=""> إضافة برنامج أو تعديله

البرامج موجودة في [`Data/applications.json`](Data/applications.json). هذا مثال لبرنامج واحد:

</div>

```json
{
  "id": "Google.Chrome",
  "en": "Google Chrome",
  "ar": "جوجل كروم",
  "category": "Browsers",
  "domain": "chrome.com",
  "desc": "Google's fast browser with sync, extensions, and a huge app store.",
  "descAr": "متصفح جوجل السريع والشائع، يدعم المزامنة والإضافات ومتجرًا ضخمًا من التطبيقات."
}
```

<div dir="rtl">

| الحقل | معناه |
|---|---|
| `id` | معرّف البرنامج في WinGet (مثلًا من `winget search chrome`) |
| `en` / `ar` | الاسم بالإنجليزية والعربية |
| `category` | أحد الأقسام الموجودة (مثل `Browsers` و`Gaming` و`Utilities`) |
| `domain` | موقع البرنامج، ويُستخدم لإيجاد شعاره |
| `desc` / `descAr` | سطر قصير بالإنجليزية والعربية |

لإرفاق شعار مع البرنامج، أضف صورة PNG في مجلد `logos/` باسم معرّف البرنامج، مثل `logos/Google.Chrome.png`.

الاقتراحات والإصلاحات مرحّب بها: افتح [Issue](https://github.com/iMeshall/MeshalBox/issues) أو Pull Request.

<a id="faq"></a>

## <img src="Assets/icons/faq.svg" width="24" height="24" alt=""> أسئلة شائعة

<details>
<summary><b>هل هو آمن؟</b></summary>

يثبّت MeshalBox البرامج عبر WinGet، مدير الحزم الرسمي في ويندوز، الذي ينزّل كل برنامج من مصدر ناشره. الكود مفتوح، والمُشغّل سكربت قصير يمكنك قراءته قبل تشغيله.
</details>

<details>
<summary><b>لماذا يطلب صلاحيات المدير؟</b></summary>

معظم برامج التثبيت تحتاجها. طلبها مرة واحدة في البداية يعني أنك لن تُقاطَع بنافذة صلاحيات لكل برنامج. إذا كنت تريد التصفح فقط، شغّله بالخيار `-NoElevate`.
</details>

<details>
<summary><b>كيف أحدّث MeshalBox؟</b></summary>

لا تحتاج لذلك. الأمر الواحد يفتح دائمًا أحدث نسخة.
</details>

<details>
<summary><b>ماذا يحذف التنظيف العميق بالضبط؟</b></summary>

فقط ما تتركه محددًا في القائمة التي يعرضها لك. المجلدات تُنقل إلى سلة المحذوفات فتستطيع استعادتها، ومفاتيح السجل تُحفظ في ملف احتياطي داخل `%APPDATA%\MeshalBox\Backups` قبل حذفها. والمجلدات المستخدمة حاليًا لا تُلمس.
</details>

<details>
<summary><b>فشل تثبيت برنامج، ماذا أفعل؟</b></summary>

**إذا كانت المشكلة في الشبكة** (يظهر بجانب البرنامج **⚠ خطأ شبكة**)، فالبرنامج نفسه سليم، لكن خادم تنزيله لم يُوصل إليه من اتصالك. يوضح لك MeshalBox السبب ويعرض **إعادة المحاولة**. وإذا تعذّر العثور على عنوان الخادم (DNS)، وهذا قد يعني أيضًا أن شبكتك أو مزود الخدمة يحجب الموقع، يعرض كذلك **إصلاح وإعادة المحاولة**: بعد موافقتك، يحوّل DNS الجهاز إلى DNS العام من Cloudflare ‏(1.1.1.1) أثناء إعادة المحاولة فقط، ثم يعيد إعداداتك كما كانت. تُحفظ إعداداتك أولًا، ولا يغيّر MeshalBox الـ DNS أبدًا دون أن يسألك.

**لأي فشل آخر**، افتح **السجل** أسفل النافذة لترى ما أبلغ عنه WinGet. السجل الكامل محفوظ في `%APPDATA%\MeshalBox\meshalbox.log`. إذا كنت تظن أن بيانات البرنامج خاطئة، افتح Issue وأرفق هذا الملف.
</details>

<details>
<summary><b>هل أحتاج لتحميل أي شيء بنفسي؟</b></summary>

لا. كل برنامج يُنزَّل ويُثبَّت تلقائيًا. الاستثناء الوحيد بعض الكيبوردات التي تكون إعداداتها من المتصفح، فيضع لها MeshalBox اختصارًا على سطح المكتب يفتح الأداة الرسمية في موقع الشركة.
</details>

<a id="license"></a>

## <img src="Assets/icons/license.svg" width="24" height="24" alt=""> الرخصة

MeshalBox منشور تحت [رخصة MIT](LICENSE).

أسماء البرامج وشعاراتها ملك لأصحابها، وتُعرض فقط للتعريف بكل برنامج.

</div>
