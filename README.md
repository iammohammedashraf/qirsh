<div align="center">

<img src="assets/splash_icon.png" alt="Qirsh" width="112" height="112" />

# Qirsh

<p align="center">
  <b>A personal finance app for Egypt, built for one person and one phone.</b><br/>
  Every account, transaction and balance stays on the device. Arabic and English.
</p>

[![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?style=flat&logo=android&logoColor=white)](https://developer.android.com) [![Framework](https://img.shields.io/badge/Framework-Flutter-02569B?style=flat&logo=flutter&logoColor=white)](https://flutter.dev) [![License](https://img.shields.io/badge/License-GPL--3.0-black?style=flat)](LICENSE) [![Builds](https://img.shields.io/badge/Builds-releases-blue?style=flat)](https://github.com/iammohammedashraf/qirsh/releases)

</div>

---

## What it is

Qirsh (قِرش) is a local-first money app for Android. It is not a product and not a service: it is the app one person uses every day, shaped by how money actually works in Egypt - accounts in pounds, instalments, gam3ya circles, paylater cards, and money lent to and borrowed from people.

Nothing is uploaded. There is no account, no server and no sync. The database is a file on the phone, and a backup is a file you keep. The app opens and works with the radio off. The only things it ever asks the network for are the day's exchange rates, and a newer build when you ask it to look for one.

## What it does today

**Accounts and balances.** Cash, bank accounts, savings, credit cards, wallets, gold (by karat and grams), and paylater cards. Every account has a balance derived from its transactions, not typed over them, and an account can be left out of the totals without being hidden.

**Currencies.** The pound is the home currency and every total is drawn in it. An account can be in another currency, including the Syrian pound, and the app converts with the day's rates from a free public feed, plus the day's gold price for gold. The rates are kept on the phone, so an app with no connection goes on using the last set it had.

**Recording money.** Expenses, income and transfers, with splits across categories, a fee carried inside the same transaction, an expression field that adds and subtracts as you type, and a keypad that takes Arabic-Indic digits as easily as Latin ones. A template logs a frequent expense in one tap, at a fixed amount or asking each time.

**Debts and people.** A debt is entered as lent or borrowed, and each person has one page: their notes, every payment, and what is still open. A payment says where the money went - a tracked account, cash, or a third party. A loan carries its schedule and its interest, and it closes at zero on its own once what was paid covers what was owed.

**Gam3ya circles.** A circle has its members, its monthly due, its turn order and a payout, and the app keeps the money that came in and the debt against each person in the same row as the bill.

**Instalments and paylater.** A plan carries its schedule, its fee and its paid amounts; a card carries its statements, its closing day and its minimum payment; a purchase becomes a plan without retyping it.

**Budgets and goals.** Spending limits with rollover and a notification before you pass them, and savings goals with progress and a target date.

**Calendar and recurring.** A calendar day opens the bill, the instalment or the person behind it; a recurring series can be paused, resumed, moved, paid or skipped, and several can be handled at once.

**Position.** One screen for where the money stands: net worth, what is safe to spend this month, the three months ahead, the month's calendar, and the trends behind the figures. Every figure opens the transactions it was made of.

**Analysis.** Three tabs - this month, year by year, and a wrapped view - and every number on them opens the rows behind it.

**Backup, restore and import.** A local, encrypted backup file, a selective export that refuses a file that would not restore cleanly, a scheduled backup to a folder you pick, and an import that checks a file before it touches the database. A ledger can also come in from Cashew, reviewed line by line before anything is written.

**The record.** A four-digit app lock, an activity log of the last 24 hours with the undo beside each entry, and a trash that holds a deleted row until you empty it.

**The small things.** Home-screen widgets for accounts, the budget and quick add, a shortcut that opens a new expense, notifications for bills and reminders, a "What's new" card built from the changelog, and an in-app update check that downloads the build and hands it to Android's installer.

**The Lab.** Experimental work sits in Settings, off until it is switched on. The bank reader lives there: it reads the messages the bank sends about your card, proposes what it understood, and writes nothing to your accounts until you accept it on a review screen.

## How it is built

Flutter and Dart, with the database on the phone (sqflite and drift), no backend and no account. The UI is Material 3 with a design system of its own; the money rules live in plain Dart with tests around them, and every screen is drawn and checked at two widths.

Android only. The app is published from this repository, not from a store.

## Where builds come from

Every build is on the [releases page](https://github.com/iammohammedashraf/qirsh/releases). Each build carries its own APK named `Qirsh-v<version>.apk`, where the version ends with the build number, and the newest build's release also carries `app-release.apk`, a stable name for the latest one. The app can update itself from those releases.

A build whose package id differs from the one installed arrives as a separate app rather than as an update of it: export a file from the old one, import it into the new one, then uninstall the old one.

## The name

It is a fork of [mina-android/Expensy](https://github.com/mina-android/Expensy). The design, the architecture and the code it started from are theirs, and the fork stays under the same **GPL-3.0** license with that attribution intact.

## Licence

GPL-3.0. See [LICENSE](LICENSE).

---

<div dir="rtl">

# قرش

**تطبيق فلوس شخصي لمصر، معمول لشخص واحد وموبايل واحد.** كل حساب وقيد ورصيد بيفضل على الجهاز. الجنيه المصري بس. عربي وإنجليزي.

## إيه هو

قرش تطبيق فلوس بيشتغل من غير إنترنت. مش منتج ومش خدمة: ده التطبيق اللي واحد بيستخدمه كل يوم، ومبني على طريقة ما الفلوس بتشتغل في مصر فعلاً - حسابات بالجنيه، وأقساط، وجمعيات، وكروت تقسيط، وفلوس مسلفة ومستلفة من ناس.

مفيش حاجة بتترفع على أي سيرفر. مفيش حساب ولا مزامنة. قاعدة البيانات ملف على الموبايل، والنسخة الاحتياطية ملف بتحتفظ بيه.

## بيعمل إيه دلوقتي

- **حسابات وأرصدة:** كاش وبنوك وتوفير وكروت ائتمان ومحافظ وذهب (بالعيار والجرام) وكروت تقسيط، والرصيد بيتحسب من القيود مش بيتكتب فوقها، وتقدر تستثني حساب من الإجماليات من غير ما تخفيه.
- **تسجيل الفلوس:** مصروف ودخل وتحويل، مع تقسيم على أكتر من فئة، ورسوم جوه نفس العملية، وخانة بتجمع وتطرح وانت بتكتب، ولوحة أرقام بتاخد الأرقام العربية زي اللاتينية.
- **أقساط وتقسيط:** خطة شايلة جدولها ورسومها والمدفوع منها، وكارت شايل كشفه ويوم قفله والحد الأدنى، والشراء يتحول خطة من غير ما تكتبه تاني.
- **سلف وناس:** القرض شايل جدوله وفايدته، والدفعة بتسجل القرض اللي اتدفعت عليه. والفلوس المسلفة والمستلفة بتتتبع لكل شخص، مع تنبيهات وتاريخ للحركة.
- **جمعيات:** الجمعية شايلها أعضاؤها والشهري والدور والقبض، والتطبيق بيحط الفلوس اللي دخلت والدين على كل شخص في نفس صف القسط.
- **ميزانيات وأهداف:** حدود صرف مع ترحيل وتنبيه قبل ما تعديها، وأهداف ادخار بنسبة تقدم وتاريخ مستهدف.
- **تقويم ومتكرر:** يوم في التقويم بيفتح الفاتورة أو القسط أو الشخص اللي وراه، والسلسلة المتكررة تتوقف وتكمل وتتأجل وتتدفع وتتخطى، وأكتر من واحدة مرة واحدة.
- **تحليل:** شاشة تحليل واحدة بأربع تابات - الشهر ده، والاتجاهات، وسنة بسنة، وWrapped - وكل رقم بيفتح القيود اللي وراه.
- **نسخ احتياطي واسترجاع:** نسخة محلية مشفرة، وتصدير انتقائي بيرفض الملف اللي مش هيسترجع صح، واستيراد بيفحص الملف قبل ما يلمس قاعدة البيانات.
- **الحاجات الصغيرة:** ودجتس على الشاشة الرئيسية، وإضافة سريعة من البلاطة أو الاختصار، وتنبيهات للفواتير والتذكيرات، وفحص تحديث جوه التطبيق بينزّل النسخة وبيسلمها لمثبّت أندرويد.

## بيتعمل إزاي

Flutter وDart، وقاعدة البيانات على الموبايل (sqflite وdrift)، من غير سيرفر ومن غير اعتماد على الشبكة في أي حاجة التطبيق بيعملها. الواجهة Material 3 مكتوبة بـDart وليها نظام تصميم خاص بيها، وقواعد الفلوس مكتوبة Dart عادي حواليها اختبارات، وكل شاشة بتترسم وتتراجع بعرضين.

أندرويد بس. التطبيق بينشر من المستودع ده، مش من متجر.

## النسخ بتجي منين

كل نسخة على [صفحة الإصدارات](https://github.com/iammohammedashraf/qirsh/releases). كل نسخة معاها ملف APK باسم `Qirsh-v<النسخة>.apk`، والنسخة بتنتهي برقم البناء، وأحدث نسخة معاها كمان `app-release.apk` كاسم ثابت للأخيرة. والتطبيق بيحدّث نفسه من الإصدارات دي.

والنسخة اللي اسم حزمتها مختلف عن المثبتة بتوصل كتطبيق منفصل مش تحديث ليه: صدّر ملف من القديم واستورده في الجديد وبعدين اشيل القديم.

## الاسم

وهو fork من [mina-android/Expensy](https://github.com/mina-android/Expensy). التصميم والمعمارية والكود اللي بدأ منه ليهم، والـfork بيفضل تحت نفس رخصة **GPL-3.0** وبنفس النسبة دي.

## الرخصة

GPL-3.0. شوف [LICENSE](LICENSE).

</div>
