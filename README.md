<div align="center">

<img src="android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" alt="Qirsh" width="112" height="112" />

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

**تطبيق مالي شخصي لمصر، مبني لشخص واحد وهاتف واحد.** كل حساب وقيد ورصيد يبقى على الجهاز. بالعربية والإنجليزية.

## ما هو

قرش تطبيق أموال يعمل أولاً على الجهاز، لأندرويد. ليس منتجاً ولا خدمة: هو التطبيق الذي يستخدمه شخص واحد كل يوم، مبني على طريقة عمل المال في مصر فعلاً - حسابات بالجنيه، وأقساط، وجمعيات، وكروت تقسيط، ومال مُسلَّف ومُستلَف من الناس.

لا شيء يُرفع إلى أي مكان. لا حساب ولا خادم ولا مزامنة. قاعدة البيانات ملف على الهاتف، والنسخة الاحتياطية ملف تحتفظ به. يفتح التطبيق ويعمل والشبكة مطفأة. وليس يطلب من الشبكة إلا أسعار الصرف اليومية، ونسخة أحدث حين تطلب منه البحث عنها.

## ما يفعله اليوم

**الحسابات والأرصدة.** نقد، وحسابات بنكية، وتوفير، وبطاقات ائتمان، ومحافظ، وذهب (بالعيار والجرام)، وبطاقات تقسيط. رصيد كل حساب مشتق من قيوده لا مكتوب فوقها، ويمكن استثناء حساب من الإجماليات دون إخفائه.

**العملات.** الجنيه هو عملة البيت وكل إجمالي يُعرض به. ويمكن أن يكون الحساب بعملة أخرى، ومنها الليرة السورية، ويحوّل التطبيق بأسعار اليوم من مصدر عام مجاني، وبسعر الذهب اليومي للذهب. تُحفظ الأسعار على الهاتف، فيواصل التطبيق بلا اتصال عمله بآخر أسعار وصلته.

**تسجيل المال.** مصروف ودخل وتحويل، مع تقسيم على عدة فئات، ورسوم داخل العملية نفسها، وخانة تعبير تجمع وتطرح أثناء الكتابة، ولوحة أرقام تقبل الأرقام العربية كما تقبل اللاتينية. والنموذج الجاهز يسجل مصروفاً متكرراً بلمسة واحدة، بمبلغ ثابت أو بسؤال في كل مرة.

**الديون والناس.** يُسجل الدين مُسلَّفاً أو مُستلَفاً، ولكل شخص صفحة واحدة: ملاحظاته، وكل دفعة، وما بقي مفتوحاً. والدفعة تقول أين ذهب المال: حساب متابع، أو نقد، أو طرف ثالث. والقرض يحمل جدوله وفائدته، ويُقفل على صفر من تلقاء نفسه حين يغطي المدفوع ما وجب.

**الجمعيات.** للجمعية أعضاؤها وشهريتها وترتيب الأدوار والقبض، ويضع التطبيق المال الذي دخل والدين على كل شخص في الصف نفسه مع القسط.

**الأقساط والتقسيط.** الخطة تحمل جدولها ورسومها والمدفوع منها؛ والبطاقة تحمل كشوفها ويوم إقفالها والحد الأدنى؛ ويمكن تحويل شراء إلى خطة دون إعادة كتابته.

**الميزانيات والأهداف.** حدود صرف مع ترحيل وتنبيه قبل تجاوزها، وأهداف ادخار بنسبة تقدم وتاريخ مستهدف.

**التقويم والمتكرر.** يوم في التقويم يفتح الفاتورة أو القسط أو الشخص الذي وراءه؛ والسلسلة المتكررة يمكن إيقافها واستئنافها ونقلها ودفعها وتخطيها، وأكثر من واحدة في وقت واحد.

**المركز المالي.** شاشة واحدة لمكان المال: صافي الثروة، والمتاح للإنفاق هذا الشهر، والأشهر الثلاثة القادمة، وتقويم الشهر، والاتجاهات خلف الأرقام. وكل رقم يفتح القيود التي كوّنته.

**التحليل.** ثلاث تبويبات: هذا الشهر، وسنة بسنة، وعرض مجمّع، وكل رقم فيها يفتح الصفوف التي وراءه.

**النسخ والاسترجاع والاستيراد.** نسخة احتياطية محلية مشفرة، وتصدير انتقائي يرفض ملفاً لن يُسترجع سليماً، ونسخ مجدول إلى مجلد تختاره، واستيراد يفحص الملف قبل أن يمس قاعدة البيانات. ويمكن أن يأتي الدفتر من Cashew، ويُراجع سطراً سطراً قبل كتابة أي شيء.

**السجل.** قفل بأربعة أرقام، وسجل نشاط لآخر ٢٤ ساعة مع التراجع بجانب كل مدخل، وسلة مهملات تحتفظ بالصف المحذوف حتى تفرغها.

**الأشياء الصغيرة.** ودجات على الشاشة الرئيسية للحسابات والميزانية والإضافة السريعة، واختصار يفتح مصروفاً جديداً، وتنبيهات للفواتير والتذكيرات، وبطاقة «ما الجديد» مبنية من سجل التغييرات، وفحص تحديث داخل التطبيق ينزّل البناء ويسلمه لمثبّت أندرويد.

**المختبر.** العمل التجريبي يقيم في الإعدادات، مطفأ حتى يُشغَّل. وفيه قارئ رسائل البنك: يقرأ الرسائل التي يرسلها البنك عن بطاقتك، ويقترح ما فهمه، ولا يكتب شيئاً في حساباتك حتى تقبله في شاشة مراجعة.

## كيف بُني

Flutter وDart، وقاعدة البيانات على الهاتف (sqflite وdrift)، بلا خادم وبلا حساب. والواجهة Material 3 بنظام تصميم خاص بها؛ وقواعد المال مكتوبة بـDart عادي وحولها اختبارات، وكل شاشة تُرسم وتُراجع بعرضين.

أندرويد فقط. يُنشر التطبيق من هذا المستودع، لا من متجر.

## من أين تأتي النسخ

كل نسخة على [صفحة الإصدارات](https://github.com/iammohammedashraf/qirsh/releases). ولكل نسخة ملف APK باسم `Qirsh-v<النسخة>.apk`، حيث تنتهي النسخة برقم البناء، ومع أحدث نسخة أيضاً `app-release.apk` كاسم ثابت للأخيرة. ويستطيع التطبيق تحديث نفسه من تلك الإصدارات.

والنسخة التي يختلف معرّف حزمتها عن المثبتة تصل تطبيقاً منفصلاً لا تحديثاً له: صدّر ملفاً من القديم، واستورده في الجديد، ثم أزل القديم.

## الاسم

هو فرع (fork) من [mina-android/Expensy](https://github.com/mina-android/Expensy). التصميم والمعمارية والكود الذي بدأ منه لهم، ويبقى الفرع تحت رخصة **GPL-3.0** نفسها مع حفظ هذا النسب.

## الرخصة

GPL-3.0. انظر [LICENSE](LICENSE).

</div>
