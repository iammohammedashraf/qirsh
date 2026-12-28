<div align="center">

<img src="android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" alt="Qirsh" width="96" height="96" />

# Qirsh

<b>A personal finance app for Egypt, built for one person and one phone.</b><br/>
Accounts, instalments, gam3ya circles and debts, with every figure kept on the device.

[![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?style=flat&logo=android&logoColor=white)](https://developer.android.com) [![Framework](https://img.shields.io/badge/Framework-Flutter-02569B?style=flat&logo=flutter&logoColor=white)](https://flutter.dev) [![License](https://img.shields.io/badge/License-GPL--3.0-black?style=flat)](LICENSE) [![Builds](https://img.shields.io/badge/Builds-releases-blue?style=flat)](https://github.com/iammohammedashraf/qirsh/releases)

</div>

<p align="center">
  <img src="docs/screens/home.png" height="480" alt="Home: net worth, the daily budget, the accounts">
  <img src="docs/screens/transactions.png" height="480" alt="Transactions: the ledger by day">
  <img src="docs/screens/entry-card.png" height="480" alt="Recording an expense on the entry card">
</p>

<p align="center">
  <img src="docs/screens/accounts.png" height="480" alt="Accounts and cards">
  <img src="docs/screens/analysis.png" height="480" alt="Analysis: the month, by category">
  <img src="docs/screens/debts.png" height="480" alt="Debts and loans">
</p>

## What it does

**The whole position on one screen.** Net worth with the figures that make it up, what is left to spend today once the bills due this month are set aside, and the accounts behind both.

**A ledger that reads by day.** Today, yesterday and every day before it, each with its own net, and every entry carrying the account it came from and the category it belongs to.

**One entry card, every time.** Expense or income, the amount, the account, the category, a fee if there was one, a note, a split with other people. The same card whether you are adding something or going back to change it.

**Accounts and cards in one list.** A balance that is cash and bank minus what the cards owe, what each account moved this month, and a card folded under the account it draws on.

**Analysis that ends in a number you can open.** The month with its income, expenses, savings rate and net; the year; and a wrapped view. Expenses break down by category and by subcategory.

**Debts per person.** What they owe you, what you owe them, and the net of the two, with a row for each person and their open records behind it.

Also in it: instalment plans and paylater cards, gam3ya circles with their turns and payouts, budgets with rollover, savings goals, a calendar of what is due, and templates that log a usual expense in one tap. In more than one currency: the pound is home, an account can be in another, and the day's rates come from a free public feed.

## Get it

Every build is on the [releases page](https://github.com/iammohammedashraf/qirsh/releases). Each carries its own APK named `Qirsh-v<version>.apk`, where the version ends with the build number, and the newest one also carries `app-release.apk` as a stable name. The app updates itself from those releases.

A build whose package id differs from the one installed arrives as a separate app rather than an update of it: export a file from the old one, import it into the new one, then uninstall the old one.

## What leaves the phone

There is no account, no server, no sync and no analytics, and the database is a file on the phone. Three things reach the network, and nothing else does: the day's exchange rates, asked of a free public currency feed; the gold price, asked of a second free feed; and, on launch, one request to GitHub to see whether a newer build exists, which is downloaded only when you tap it. The rates are kept on the phone, so the app works with no connection and simply uses the last ones it had.

A backup is a file you keep. Give it a password and it is encrypted with it; leave the password blank and it is plain JSON.

## How it is built

Flutter and Dart, with the database on the phone (sqflite and drift) and no backend. Material 3 with a design system of its own; the money rules are plain Dart with tests around them, and every screen is drawn and checked at two widths.

## The name

It is a fork of [mina-android/Expensy](https://github.com/mina-android/Expensy). The design, the architecture and the code it started from are theirs, and the fork stays under the same **GPL-3.0** license with that attribution intact.

## Licence

GPL-3.0. See [LICENSE](LICENSE).
