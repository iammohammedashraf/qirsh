# Decisions

Append-only. Each entry states what was decided, by whom, when, and what it
supersedes. Nothing here is edited after it is written; a later entry that
changes a decision says so and names the one it replaces.

## D-001 - Arabic-Indic digits with the ordinary comma and dot

**Decided** by Mohamed, Dec 22, 2026, after seeing the 1.22.1.2.131 frames:
"Leave it. Your reasoning holds: the field and the keypad have to be one
numeral system, and a separator the keypad cannot produce is worse than a
separator that is typographically off."

**What it means.** Arabic writes Arabic-Indic digits (٠١٢٣٤٥٦٧٨٩) with an
ordinary comma between thousands and an ordinary dot before the decimals:
٤٢,٩٨٩.٥٠. Every other language writes Latin digits with the same two
separators. The numeral set is chosen once, from the app's language, in
lib/utils/numerals.dart (`arabicGroup`, `arabicDecimal`), and every figure in
the app goes through it. The amount field and the parser that reads it use the
same pair, so a field and the keypad under it are one numeral system.

**Supersedes** the Dec 20, 2026 plan recorded in the design notes ("one
number-format layer giving Arabic-Indic digits and ٫"), which the first version
of the layer implemented in commit f5a4c1d and commit 66bca91 changed hours
later. That note is out of date on this point; this entry is the current word.

**Not to be reopened** by the amount sweep. The sweep carries this formatter as
it is. If it is ever revisited, it moves before such a sweep, never after.

## D-002 - The language picks the numeral set, and a display setting overrides it

**Decided** by Mohamed, Dec 22, 2026, 11:43pm, as an addition to D-001, after a
complaint from someone reading the app in Arabic who did not want Arabic-Indic
digits: a display setting that unifies digits to Western 123 regardless of the
interface language.

**What it means.** Two layers, not one. The interface language still chooses
the numeral set by default, exactly as D-001 says: Arabic writes Arabic-Indic
digits, every other language writes Latin digits, with the ordinary comma and
dot in both. Above that, a display setting lets the reader unify every figure
to Western 123 whatever the language is. lib/utils/numerals.dart stays the one
place that carries the choice, so every figure still comes through a single
layer: it gains a second input, not a second formatter.

**Built.** Round "additions and decimals", on a branch off 12f32f8. The field
is `AppSettings.numeralStyle` ('auto' | 'latin'), carried in a backup; the
layer is `Numerals.setStyle`, applied where the app already picks the language.
The twenty-two Arabic strings that carried Arabic-Indic digits as literals are
placeholders now, so the setting reaches a count in a sentence and not only a
figure; the four that no screen calls were left as they are. The Android budget
widget is handed the two figures already written, so it follows the setting
instead of the phone's locale.

**Does not supersede** D-001. That ruling, its reasoning and the separator pair
stand. This adds an override above the language; it does not reopen what D-001
settled.

## D-003 - The faded decimals belong to the hero figures only

**Asked** by Mohamed, Dec 22, 2026, 11:54pm, relayed by main: the small faded
decimals read badly on small cards, and their appearance should be confined to
particular cards and particular screens rather than every card.

**The rule.** The faded, smaller fraction is only for a figure that is the one
big number in its card or screen: the entry amount, safe to spend, net worth,
and the Home hero metric, which is the day headline spend and the month
projected balance. Everything else prints its fraction at the figure's own size
and colour, like the rest of the number.

**What it does not change.** The fraction is printed even when it is zero, in
his words at 11:55pm: "الرقم العشري موجود حتي لو ٠". So formatAmount stays
exactly as it is, no row, list, tile or total changes, and nothing that pins a
trailing .00 moves. The Arabic hero exception in ember.dart also stays: a
shrunken ".00" still has to be avoided there, because a zero fraction is still
printed.

**What it changes.** Three cards lose the treatment and go back to one figure,
one size, one colour:

- the Home accounts total, lib/widgets/home/accounts_overview.dart
- the goals screen's total saved, lib/screens/goals_screen.dart
- an account's own balance on its page, lib/screens/account_detail_screen.dart

The treatment is chosen per call site, by `EmberMoneyVariant.hero` in
lib/theme/ember.dart, so this is three call sites and no formatter.

**Built.** Round "additions and decimals", on a branch off 12f32f8: the
three call sites named above drop `EmberMoneyVariant.hero` and nothing else
moves - the formatter, the zero fraction and the Arabic hero exception are
untouched.

## D-004 - The deeper sheet, with a dark wash under it

**Chosen** by Mohamed, Dec 23, 2026, 12:33am, on the pair of frames drawn over
a bright page: the deeper sheet at 0.72, with one condition, in his words: "انا
بحب الحاجات الغامقة ف مش عايز حاجة ملهاش لازمة اضطر اعدلها بعد كدا" - he likes
dark things, and does not want something unnecessary he has to fix later.

**What it means.** Every sheet draws on the deeper draft: blur 32, dim 0.18,
radius 30, no hairline, fill 0.72, and a black wash at 0.66 between the blur and
the fill, inside the pop-up's own corners. The wash is the answer to the
condition. At 0.72 with nothing under it a bright page behind the sheet lifts
the surface to a grey slab, measured 60-80 of 255 over a card reading 202; with
the wash the same scene reads about 30, which is what the opaque sheet it
replaces read, while a card behind it still lifts it by a few units and the page
above the edge keeps the lighter dim that lets the blur be seen.

**What it replaces.** The frosted draft, fill 0.94, blur 18, dim 0.34, radius
22, which every sheet drew on since the glass round began. That one measured
opaque: a bright card behind it moved the surface by one unit out of 255, which
is why the frame over a bright page was drawn in the first place.

**Not changed.** No sheet's content, no card's corner, no other surface in the
app.

## D-005 - The activity log: 24 hours, append-only, in the app's own table

**Asked** by Mohamed, Dec 22, 2026, 11:43pm: a log of what happens in the app
covering the last 24 hours only, recording every activity including delete,
restore and edit, where tapping a row opens the thing if it still exists.

**What it is.** A new table, `activity_log`, schema 47 to 48, additive. One row
per change: when, which action (added, edited, deleted, restored, imported,
backup_restored, trash_emptied), which kind of record, its id, and the label it
carried at the time. The label is a picture of the object, so a row still reads
after the object is gone.

**The window.** Rolling from now, not the calendar day. Pruned on every write
and on open; no background job. Never in a backup: it describes this install's
last day, and a restore clears it and writes the one row saying a backup came
back.

**Deletes.** The app's deletes are hard, so a deleted row opens the Trash only
for the kinds the Trash keeps; everything else reads Deleted and does not open.

**Where it lives.** Settings, beside the changelog, because that is where the
app already keeps its record of itself. It moves with the Settings revamp when
that lands.

## D-006 - A release is cut only from its tag, and a published asset is never replaced

**Decided** by Mohamed, Dec 24, 2026, after v1.22.8.0's assets were replaced: the
damaged release stays exactly as it is, and a build on main is never again able
to publish under a version it is not.

**The event.** Build APK published on every push to main, under whatever version
the record named. Run 51588974569 built main at 1b59f32, a merge that cut no
version, and wrote its APK over v1.22.8.0's two assets at 13:09Z: 34,568,879
bytes, sha256 `c556510193e271c5868d106f7703751e97103f154a46b487f3ad53672b70fd5c`,
in place of the file that shipped at 11:17Z, 34,503,343 bytes, sha256
`0ec46593fc158679ab56ac696b80387af070155e5562b96a2729e26876e212de`, versionCode
150 either way. The original bytes survived as run 51573746263's `qirsh-apk`
artifact, and the release was restored from it the same day: both names carry
34,503,343 bytes and `0ec46593` again. The `qirsh` pointer still carries
`c5565101` and is left alone until the next release moves it.

**The rule.** A tag is the only thing that can publish. `build.yml` runs on a
push to main and on a tag, but the publish step and the pointer step exist only
for a tag ref, so a build on main ends at its artifact. The tag names the build
(`v1.22.9.0.151`): its last group is the version code and the whole of it is the
version name, and the record must already say the same or the run stops before
it compiles. Publishing also stops when the tag does not resolve to the run's
own commit, and when the release already carries the version's asset, because a
re-cut takes a new number rather than moving a file someone may already have
installed from.

**Why the tag carries the build number.** A four-part tag cannot say which build
it is, so the build number could only come from the record, which is the drift
this is meant to end. The release number is still the first four groups and the
numbering rule is unchanged; the tag is just the one place that names the build.
The updater reads the version from the asset name, not the tag, so nothing
downstream depends on the extra group.

**Supersedes** the comment the workflow carried until this date ("later builds of
the same version land on the same release as new assets"), which described the
behaviour that replaced 150's file.

## D-007 - A round reaches main as reviewed pieces, and the record commit is exactly five files

**Decided** by Mohamed, Dec 25, 2026, relayed the same morning, after the gate
repair: the reviewer behind the pull-request gate cannot read a diff beyond
roughly 150 to 200 changed lines. It split the diff, the chunks were
rate-limited, and the gate counted a half-read review as a pass. It no longer
does; a partial review is red, and it stays red on a round of six or seven
thousand tokens.

**The rule for a round.** A round reaches main as one or more pull requests of
about 150 to 200 changed lines each, each reviewed whole on its own head, merged
when green. A round corrected after review takes a fresh pull request rather
than another push to the same one, because the gate cannot see a review of a
head that has moved and is not taught to trust the reviewer's own account of
what it read. A split follows surfaces, one screen's change with its own tests,
never directories: a test rewrite reviewed without the change it tests is a
weaker read than the two together, and the point of the split is a better read,
not a smaller number.

**What the split may not touch.** One build at the end of the day, one work key,
one changelog line per round. The split lives in the pull requests, never in the
record: a reader of the changelog sees one line for the round, as before.

**The record commit.** A record-only commit goes straight to main immediately
before the tag, and it is exactly these five files: `CHANGELOG.md`,
`pubspec.yaml`, `android/app/build.gradle`, `lib/utils/app_version.dart`,
`lib/generated/changelog.g.dart`. Nothing else, and no new file: a new file is a
change nobody has seen before, which is what the exception must not cover.
Anything else under `lib/` or `test/` goes through a pull request however small.
If a future round needs a sixth file in the record commit, that is a question to
Mohamed, not an addition to this list.

**Why the two lib files count as record.** `app_version.dart` holds three
constants and no logic, and `changelog.g.dart` is generated from `CHANGELOG.md`
by `tool/changelog.dart`; neither carries behaviour, and the gate already fails
when the generated file disagrees with the record.

**Why the tag keeps the exception.** The record commit has to sit immediately
before the tag so the tag cuts on the head that was built; a pull request round
trip in between is one more chance for something else to merge and for the tag
to cut on the wrong tree.

## D-008 - The category chip stays on a row that has no title of its own

**Decided** by Mohamed, Dec 25, 2026, at 12:23, asked at 08:22 with the row and
the card drawn both ways: "اوافق علي قرارك. تفضل ظاهرة." - the chip stays
visible.

**The question.** After the correction that put the row's title back to the
entry's own words, an untitled entry reads its category name twice: as its
title, and as the chip under it. The alternative was to hide the chip on exactly
those rows. It went to him rather than being settled by a default, because his
correction that morning was that the chips had been taken away at all.

**The rule.** The chip stays where it always was, on every row, including a row
whose title is the category name. Nothing hides it, and no later round hides it
on his behalf. The question was asked and answered; a default did not decide it.

**What this does not cover.** The card's category row is a different thing. For
an untitled entry the card printed the category as its title and again as a row,
because 444d1bb9 removed the guard that suppressed that case. The guard returns
in the next build. That is not a reversal of this decision: the row keeps its
chip, and the card stops printing the same name twice.

**Two defects found after the fact.** The read of the head that shipped this
evening also found a blank title in an untitled entry's delete confirm. Both
defects are carried in the next build rather than dropped.

## D-009 - The reviewer reads one chunk, and a partial read is never a pass

**Decided** by Mohamed through the main agent, Dec 26, 2026, after a day in
which every head that mattered came back PARTIAL-REVIEW: the reviewer runs one
chunk, and a coverage footer that names files it did not read is a PARTIAL-REVIEW
that is not a pass.

**The question.** The reviewer's chunk runner dispatches every chunk at once
against a per-minute token budget of 8,000. That made a review a coin toss: a
four-file head of 5,058 characters, about 1,400 tokens of diff, was split into
three chunks and two of them died on a rate limit, and the required check
reported "2 chunk(s) failed" on a change nobody had read in full. Three chunks
at a 7,500 ceiling had asked for about 22,500 tokens in one minute on 25
December.

**The rule.** One chunk. The per-minute budget then carries about 7,500 tokens
(2,500 of prompt plus up to 5,000 of diff). A head too big for that one call is
honestly partial, with the files it left out named in the coverage footer, and
the review gate reads that as PARTIAL-REVIEW. The head is split rather than
merged, and nobody reads the green and stops at it.

**The trade, written rather than implied.** At this budget a genuinely large
pull request cannot be read whole. The answer to that is a bigger budget, not a
bigger lie.

**What this corrects.** The lesson is not that diffs must stay under 5,000
tokens. The binding constraint was never the ceiling; it was whether a diff
chunked at all. Three separate mechanisms each reported success while having
read less than the whole: a clip that took a source file and left its test, a
`/review` comment whose run publishes against the default branch's commit and so
can never bind to a pull request head (a head is re-reviewed by closing and
reopening the pull request, which is a `pull_request` event), and parallel
chunks that died without failing the run.

**Known and open.** The gate's clip count is `len(re.findall("Clipped large
patch for file:", log))`: occurrences of a log line, not distinct files. A
one-file diff reported "2 file(s) clipped", so the arithmetic in the
description overstates. The presence of the line is still true evidence of a
clip; the count is not. It gets its own head.

## D-010 - Ten things the review gate taught us on 26 December

**Decided** by Mohamed through the main agent, Dec 26, 2026, after a day in
which every head that mattered came back PARTIAL-REVIEW and three separate
mechanisms each reported success while having read less than the whole.

1. **The verdict is the commit status, not the check-run colour.** A green
   `reviewer (PR Agent)` check beside a failing `review/pr-agent` status means
   the gate is unsatisfied. Land after the status, never after the tick.
2. **A review started by a comment cannot bind to a head.** An `issue_comment`
   run publishes against the default branch's commit, so the gate - which
   matches runs by the pull request's head - can never see it. The trigger that
   binds a review to a head is a `pull_request` event: close the pull request
   and reopen it. Every `/review` we posted today produced a verdict the gate
   was right to ignore.
3. **Parallel chunks against a per-minute budget are a coin toss.** Three chunks
   at a 7,500 ceiling asked for 22,500 tokens in a minute against 8,000; a
   four-file head of 1,400 tokens of diff lost two of its three. One chunk, one
   call.
4. **A coverage footer that names files it did not read is a PARTIAL-REVIEW,
   and PARTIAL-REVIEW is not a pass** however green the reviewer's own check-run
   is. The head gets split.
5. **A finding is dispositioned, not obeyed.** The reviewer reads a chunk of a
   file and can call a correct line wrong: a nullable assignment inside a null
   check, an import that resolves a symbol it cannot see. The disposition cites
   the enclosing context, or it reads as an opinion.
6. **The finding id must be a bare whitespace-separated token** in the
   disposition comment. `(review comment 123456)` does not match; `123456` does.
7. **The clip count counts log lines, not files.** `coverage()` counts
   occurrences of one log message, and the fallback chain writes it once per
   attempt, so a one-file diff reported "2 file(s) clipped". The presence of the
   line is true evidence of a clip; the arithmetic is not.
8. **A stacked pull request merges into its base, not into main.** A test head
   opened against a fix branch lands on that branch, and needs a second pull
   request to reach main. Check the base before merging, and carry it the rest
   of the way.
9. **A branch cut before a neighbour landed shows that neighbour's work as a
   revert.** Fetch main and rebase immediately before marking ready, not when
   the branch is cut; a diff against today's main otherwise reads as a deletion
   to anyone who did not do the merge.
10. **A slow preview is waited on; a queued one is a different problem.** Twelve
    minutes on a preview is slow, not broken, and merging past it lands an
    unbuildable commit. Twenty minutes with no progress means the run is queued
    behind another, which has its own answer.

## D-011 - A string-only head is reviewed by its table and a mechanical check

**Decided** by Mohamed through the main agent, Dec 26, 2026, after the copy sweep
spent a day proving that a translation head cannot pass a review that reads diffs.

**The question.** Every copy head came back PARTIAL-REVIEW, and never because of a
finding. The reviewer's one chunk carries about 5,000 tokens of diff and the head
that failed carried 5,729: nine Arabic strings in the ARB and the same nine in the
generated localizations, 6,144 characters. It clipped the ARB, published "no major
issues detected" over a file it had not read, and the gate - rightly - refused the
head. Slicing smaller works and costs a review and a twelve-minute preview per five
strings; seventy-one strings that way is a day of ceremony around a language fix.

**The measurement, where heads get sized.** The limit is the reviewer's logged
token total, and 3,500 is the line to work to. Arabic costs about 1.6 tokens per
character against Dart and 2 per byte, and a copy head is many small hunks - one per
string, in the ARB and again in the generated file - so it pays the reviewer's
context overhead once per string where a Dart head pays it once. An Arabic ARB head
is read whole at about 2,400 characters: four or five strings. Sizing a copy head by
characters alone, or by changed lines, overstates what fits by a factor of two.

**The rule.** A head is string-only when its diff touches nothing but the ARB files
and their generated localizations - no Dart logic, no layout, no key added or
removed. A string-only head may carry a whole surface in one head, and it is
reviewed by two things instead of by the diff reader:

1. **The mechanical check**, `tool/check_strings.py`, published as the status
   `strings/mechanical` by the `String-only check` workflow. It proves that every
   ARB in the diff parses; that no key was added or removed; that every placeholder
   a changed string had it still has, with the same name and the same number of
   uses; that every placeholder keeps its form, because a plural rewritten as a
   plain placeholder keeps the name and loses its branches; that every plural in an
   Arabic string carries the branches Arabic needs - one, two, few, many, other,
   with `=1` and `=2` accepted as the exact forms this project writes; that no key
   is repeated and no Arabic value is empty where English has text. The seventh
   check, that the generated file matches `flutter gen-l10n`, is the required
   `preview` check, which runs it on every head.
2. **The table, read by a person.** The head's body carries every string from -> to,
   and Mohamed reads it and answers the same day. An Arabic string is something a
   person judges; a token-dense diff is not something the reviewer can see.

**The verdict.** On such a head the gate publishes success as `STRING-ONLY`, and
the description says what was reviewed: placeholders and keys intact by
`strings/mechanical`, reviewed by its from-to table, not by the diff reader. If the
reviewer also ran and posted a finding, the finding still counts and the head is
`FINDINGS-OPEN` as before. A string-only head whose mechanical check is red, or
whose diff reaches outside the strings, gets the ordinary path and the ordinary
verdict: PARTIAL-REVIEW is still not a pass for it.

**What this does not cover.** A head that adds a key is not string-only, even when
the only file it touches is an ARB: a new key is a change nobody has seen, and the
review that would catch its use is the diff reviewer's. When it is unclear which
side a head is on, it is not string-only.

**Why not fix the reviewer instead.** A bigger token budget would read the copy head
and would also make every other review more expensive and slower; the reviewer's
model is not the tool for judging whether Arabic reads well, and the person who
owns the wording is. The mechanical check covers the ways a copy change actually
breaks something, and the table covers the rest.

**What does not fit, and how it lands.** A head that cannot be made small enough
to be read whole - a new tool file, a generated artefact, a migration - is read by
a person, and the merge message says who read it and what they read, line by line
and check by check, and names what was run against it. That is not an exception to
the gate: it is the gate being honest about the difference between nobody looked
and a person looked. It is the same shape as #100 and the trimmed runner head, and
it is written here rather than in a new document so the next person finds it beside
the rule it belongs to. `tool/check_strings.py` landed this way on 26 December: the
reviewer clipped it on four attempts at 4,268, 4,330, 4,687 and 4,637 diff tokens
against a ceiling just under 4,200, and a 124-line tool file does not get smaller
than its checks.
## D-012 - The copy sweep is measured by reading, not by matching words

**Decided** by Mohamed through the main agent, Dec 26, 2026, after a count he was
about to quote to a user turned out to be wrong by a factor of seven.

**What happened.** The remaining colloquial Arabic in `app_ar.arb` was counted by
matching a list of markers - مفيش, اللي, ده, مش, بتاع, زي, عشان and their
neighbours - across every string. It reported about eighty strings left after the
everyday screens and about seventy after that. Reading the same strings instead
found nine: the markers match inside perfectly good MSA. المصروفات tripped on مش,
الفاتورة on a substring, المستحق and المستبعد on اللي inside a different word, and
"فاتح" on فات. A list of markers cannot tell العامية from الفصحى because the two
share almost all of their letters.

**The rule.** A copy surface is measured by reading its strings and saying which
ones are colloquial, one at a time, and the count that goes to the user is the
count after that read. A marker list may be used to *find candidates*, never to
produce a number. When a count turns out wrong, the correction goes to the user
with the reason, because a number he would have quoted is worse than no number.

**What this does not change.** The sweep itself: one surface a head, the from-to
table in the body, the seven mechanical checks green, and no figure, period or
action moved. Only how the work left is counted.

## D-013 - `github.ref` on a workflow_run event is the default branch

**Recorded** Dec 26, 2026, after a fix that looked right and changed nothing. The
emulator workflow runs from `workflow_run`, and on that event `github.ref` is always
`refs/heads/main` - even when the build that triggered it was a tag push. A concurrency
group keyed on `github.ref` therefore puts a release's device run in the same group as
main's, and the release's run is cancelled exactly as it was before the fix. Key such a
group on `github.event.workflow_run.head_branch`. A workflow triggered by `push` does not
have this problem: there `github.ref` is the pushed ref, which is why the build half of
the same change worked and the emulator half did not.

## D-014 - The published changelog entries keep the register they were written in

**Decided** by Mohamed through the main agent, Dec 26, 2026, at the end of the copy
sweep, when the what's-new card's live strings moved to MSA and the question came up
of what to do with the 109 Arabic entries already published.

**The rule.** The card's live strings are app UI and follow the app's MSA rule. The
published entries are a historical record and keep the register they were written in.
The change of voice is visible at the version it happened - colloquial before 167,
plain MSA from it - rather than spread backwards over the archive.

**Why.** Each entry is a record of what that release said at the time; rewriting the
archive to match today's voice makes it a record nobody ever read. He has read most of
them, and a card that silently changes words he remembers is a small lie about
something he can check. A product's voice changing on a known date is the truth about
what happened; a corpus that was always this way is not.

**What this does not cover.** A live string that is still colloquial anywhere in the
app is a defect of the app's voice, not of the record, and is swept as ordinary copy
work.

## D-015 - A release note may not claim a device run before it has completed

**Decided** by Mohamed through the main agent, Dec 26, 2026, after two published
release bodies claimed a device run neither release had.

**The rule.** A release note says what changed. It may not claim that a device run
proves anything until that run has completed; the run's result is reported separately,
when there is one. The same goes for the in-app card, which is baked into the APK and
cannot be corrected without a rebuild.

**What happened.** 167's note and 168's note both said the emulator walk and the three
screenshots were that build's first run on a device. Neither had a run: 167's was
cancelled at 14:47, the run on the commit after it at 15:39, and 168's own at 15:39 as
well. The last green device run was 51950394778, on 166's commit. Both bodies carry a
correction now - appended, not deleted - because a body that never mentioned the claim
and a body that says why are not the same thing.

**The pattern, three times in one day.** A green check that was not a verdict; a
review that read the test and not the source, and was reported as a pass; and a card
that claimed a run it had not had. Each was a claim published before the evidence
existed, and each looked correct at the time it was made.

## D-016 - A comment-triggered review can never satisfy the gate

**Decided** by Mohamed through the main agent, Dec 26, 2026, after #137 and #138 both
stalled on a reviewer that had run and a gate that could not see it.

**What happens.** The gate binds a review to a head by asking GitHub for runs of
`pr-agent.yml` whose `head_sha` is the pull request's head, and keeping those whose
review step actually ran (`review-gate.yml`, the `runs = [...]` line). A run started by
an `issue_comment` event executes on the default branch, so its `head_sha` is the
default branch's head and never the pull request's. The gate therefore finds no run,
and publishes `failure` with the description "no PR Agent run names this head" - on a
head that was reviewed, by a review the gate itself asked for.

**Why it matters.** `/review` was documented in `pr-agent.yml` as the way to re-ask.
It is not a way to pass the gate. It produces a review nobody can bind to a head, so
the cycle it was meant to rescue is the cycle it wastes. Twice on 26 December: #137 on
c74e85b2 and #138 on 99525d00.

**What does work.** Only a run started by the `pull_request` event carries the pull
request's head as its `head_sha`: `opened`, `reopened`, `ready_for_review` or
`synchronize`. Closing and reopening the pull request is the reliable way to get one,
because `reopened` fires on the head as it stands. Re-running the existing run would
also do it, and is not available: the build token has no `actions:write` (the dispatch
endpoint answers 403).

**If someone fixes it rather than living with it.** The reviewer should publish its
verdict on the head it actually read - a check-run or a status posted on that sha
through the API - and the gate should accept that as the review of the head. That works
from any trigger. Until it exists, the record should say plainly that `/review` is not
a way to satisfy the gate, so nobody spends another cycle on it.

**What it does not change.** The gate's refusal was correct in both cases. It refused
to pass a head no bindable review named, which is what it is for; the fault is in the
path that offered a review the gate could not use.

**A reopen fired in the same command as a push names the head it replaced.** Observed on
#175, Dec 27, 2026. The push and the close/reopen went out in one breath, and the
`pull_request` run the reopen started carried the *previous* head as its `head_sha`: the new
head had no run at all, and the gate published "no PR Agent run names this head" - absent,
not a coverage red. Reopening again once the pull request reported the new head put the
reviewer on it, first time.

The wait is the whole of it. A reopen's event is built from the pull request as GitHub holds
it at that moment, and a push that has not yet landed in the pull request's own state leaves
the reopen naming the head it replaced. So after a push, read the pull request's head back
and reopen only once it is the head you pushed. Absent is the one state that must never be
mistaken for a pass: it produces the same failure the gate publishes for a head nobody
reviewed, which is indistinguishable from a head the reviewer refused.

## D-017 - A guard is proven both ways, or it is decoration

**Decided** by Mohamed through the main agent, Dec 26, 2026, on the guard that came out
of the device walk's nested test.

**The rule.** A test that exists to catch a fault has to be shown failing on the fault
and passing on the fix, in the same session, with the failure naming the thing it
caught. A test that has only ever passed is a claim about the test, not about the code.

**The rule in one line.** The guard has to be shown failing against the bug it was written
for, not only passing against the fix; a guard that has only ever been seen green is
untested, whatever colour it reports.

**The example.** `test/integration_test_shape_test.dart` (#141) reads the device walk and
reports the brace depth of every test in it. Against main as it stood before #139 it
fails and names line 114, which was the live fault; against main with #139 merged it
passes. Both runs are in the pull request. That is the shape to copy.

**The failure it replaces.** A guard that cannot be false, plus a test asserting
something always true, is worse than nothing: it buys a green check and no coverage, and
it makes the next reader believe the surface is watched.

## D-018 - A red verdict blocks the head it names, and nothing routes around it

**Decided** by Mohamed through the main agent, Dec 26, 2026, after an accounting of the
day's 56 merges turned up one that went in red.

**The rule.** A red `review/pr-agent` verdict on a head blocks that head. There is no
stated-read path around it, no "I read it myself" exception, and no merge that may land
once its own verdict has gone red. If a head cannot be read whole, the head gets smaller
or the reviewer gets fixed (D-016); the verdict is not overruled. A merge after its own
red verdict is the exact failure the gate exists to prevent.

**The example.** #116, `tool/check_strings.py`: verdict published 14:49:58 as
PARTIAL-REVIEW, "the review did not read the whole diff: 0 chunk(s) failed, 4 file(s)
clipped"; merged 14:51:19, eighty-one seconds later. It was merged before this rule was
stated, and it is the reason the rule is stated. The file is the mechanical check that
stands behind every string-only head, so the one piece of machinery whose whole job is to
be the reviewer for copy heads went in on a review the gate had refused. It is not
reverted: it is proved instead, by showing it failing on a wrong string and passing on a
right one (D-017), which is the evidence a review of it could not have given.

**What is not a breach.** The three midnight merges - #50, which had no verdict at all,
and #51 and #52, which were red - were made before the gate worked on 26 December. They
are recorded as before the gate rather than as exceptions to it, and they are the last
heads in this repository that may be described that way.

**What the day's count also showed.** Seventeen of the 56 merges had a review in which
the reviewer fell back to a smaller model. All seventeen were green on coverage, but
nothing in the verdict said which model had done the reading. From this date the gate
names a fallback in its own verdict line, at the front, so a head passed by a fallback
model looks different at a glance from one passed by the configured model.

## D-019 - For machinery and a harness, what it does after it lands is the proof

**Decided** by Mohamed through the main agent, Dec 26, 2026, when two machinery heads
(#117, the review gate's own workflow, and #139, the device walk's fix) had been read
only by a fallback model and could not be re-reviewed after merging.

**The rule.** A review is the best evidence available for a change whose effects are
invisible until much later. Where the effects are immediate and observable, the
observation outranks the review. For machinery and for a harness, the proof is what the
thing does once it is running, not what a reviewer said about it before.

**What it settles.** When a fallback review is acceptable and when it is not. It is
acceptable for a head whose behaviour is exercised within hours of landing - the gate
kept refusing clipped heads and unreviewed heads for six hours after #117, and 170's run
answers #139 on a device. It is not acceptable for app code whose effects surface only
in his hands days later, where nothing else will notice a mistake.

**The example.** #117 and #139 were left as they were rather than reverted and re-landed.
A re-review would have told us what a model thinks of a diff that had already been
exercised all evening, and the observation was the stronger evidence.

**What it does not license.** A fallback on a head nobody will observe is still a
fallback. The rule needs an observation, not an intention to have one.

## D-020 - A finding is answered, not obeyed

**Decided** by Mohamed through the main agent, Dec 26, 2026, on the first wrong finding
the gate held a head red for.

**The rule.** The gate requires every inline finding on a head to carry a disposition.
That makes the reviewer's mistakes into work, and the work is to answer them, not to
satisfy them. Changing working code to satisfy a bad finding is worse than the finding:
the code was right, the report was wrong, and only one of the two is in the app.

**The example.** On #138 the reviewer reported `shownMovements` as "created but never
used, so the intended filtering does not take effect". It is used in three places in
`lib/screens/account_detail_screen.dart` on that head - line 153 where it is built, line
794 where the section tests it, line 797 where the section draws it - and the finding
reads as though the section still drew the unfiltered list. It was written against the
branch's first commit, before the section was switched over. The disposition was a
comment on the pull request naming the finding's id and quoting the three lines; the
code was not touched and the verdict went green.

**Why it needs saying.** A gate that must be satisfied will, sooner or later, be
satisfied by whatever makes it quiet. Naming this now is what stops the next one from
being a code change made to please a machine.

## D-021 - The token can step over main's protection, and the bypass has one use

**Decided** by Mohamed through the main agent, Dec 26, 2026, after the record commit for
1.22.11.15.170 landed on main while the push answered "2 of 2 required status checks are
expected".

**What is actually configured**, read from the repository rather than inferred from the
message:

- `main` carries classic branch protection with two required status checks, `preview` and
  `review/pr-agent`.
- `enforce_admins` is **false**, and there are no rulesets at all.
- The push was made with the owner's token, which is an administrator.

So the commit landed because an administrator pushed it, and the "2 of 2 required status
checks are expected" line is a warning printed to an administrator, not a refusal. Both
facts were true at once, which is why they looked contradictory.

**What it means.** The gate has been holding tonight because the lane chose to honour it,
not because the branch made it. Every commit merged since the gate started could have
been pushed straight to main the same way. A protection rule an administrator can step
over silently is a habit, not a protection.

**The rule.** The bypass is used for one thing: the D-007 record commit, which must be
atomic with its tag, and which is exactly the case the exception exists for. It is never
used for code, for a fix, or to rescue a head the gate has refused. A code commit on main
outside a pull request remains the failure D-010 and D-018 describe, and the fact that it
is possible does not make it permitted.

**What would have to change for the branch to enforce it.** `enforce_admins` set to true.
That would also stop the record commit, so the release path would then need one of two
things: the record commit routed through a pull request, with the tag pushed only after
it merges - which lets the record and the tag disagree while the PR waits - or a ruleset
that names the release job as a bypass actor and nothing else. Neither is chosen here;
this entry records the hole and the one use it has, so that the next reader knows the
difference between the gate holding and the branch enforcing.

## D-022 - A card is written from the log, and the log's files count as well as its subjects

**Decided** by Mohamed through the main agent, Dec 26, 2026, after a card and its build
disagreed for the third time in one day.

**The rule.** A release card is written from the range
`git log <previous tag>..<record commit>`. That range is read for the files it touches as
well as the subjects it lists. A head that touches `lib/l10n` or a screen file that
carries strings is a surface change whatever its title says, and the card names it. A
commit can be in the range, and in the APK, while its subject says nothing about the
screen it carries.

**What it produced.** Three cards today named something other than what the build
carried. 1.22.11.14.168's named five screens and carried four, because the position
screen's pull request merged at 18:10, after that build's cut. 1.22.10.0.152's named the
fees work and not the imported-category rule it shipped. 1.22.11.15.170's was silent
about the position screen's nine strings, which it carries by ancestry - #126 is an
ancestor of its record commit - while he had been told the wording would arrive in the
next update after 168. The first two were caught by accident, reading a merge list
against a card.

**Why.** The card is the only account of a build he reads, and the copy baked into the
APK cannot be corrected without a rebuild. A card that repeats commit subjects is a
summary of the log, not of the build.

**What this does not cover.** The card still may not claim a device run before it
completes (D-015), and a correction to a published card is appended to it, never folded
into it (D-014).

## D-023 - The record commit goes through a pull request, and no bypass is left behind

**Decided** by Mohamed through the main agent, Dec 26, 2026, after D-021 showed that
main's protection was a habit rather than a rule while `enforce_admins` stayed false.

**The order.** A round still reaches main as reviewed pieces. What changes is the end of
it: the record commit is made on a branch, opened as a pull request, reviewed by the same
gate as everything else, merged, and only then is the tag pushed - on the merged commit,
so the tag names a commit that is on main together with its record.

**Why this way, and not a named exception.** D-021 put two options on the table: a ruleset
naming the release job as a bypass actor, or reordering the release so that nothing needs
to pass over the protection. The second is chosen. A named exception is a permanent hole
with a friendly name, and every future reader has to trust that only the release uses it.
Reordering removes the need instead of licensing it.

**What it costs.** The record and the tag are no longer written in the same instant:
between the merge and the tag push, main carries a record commit whose tag does not exist
yet. That window is seconds and it is visible. A gap anyone can see is a better trade than
a rule anyone can step over.

**What it depends on.** `enforce_admins` set to true on main, so the owner's token cannot
push to main either. If a release ever cannot go through its pull request, that is a
question for Mohamed through the main agent, not a bypass.

**How it is proven.** By the next release, cut end to end under this order, with the cost
of each step reported. A release that breaks under it is a finding about the order, and
the answer to a broken order is to fix the order, not to step over it again.

**The result, measured on 1.22.11.16.171.** That release was cut under this order and it
held: the record commit went to `record/1.22.11.16.171`, through the gate on its head
(reviewer, strings and preview), merged as `b9afd478`, and the tag was pushed on that
merged commit two minutes later. The tag's build published the release and moved the
pointer exactly as it did before, because both steps key off the tag ref and never off the
push that used to carry the record.

**What it cost.** About twelve minutes of gate between the record commit and the tag, on a
five-file head of version numbers and prose. The record and the tag are no longer written
in one motion: there is a merge between them, and the window D-023 accepted is a merge
wide rather than an instant. One operational wrinkle worth writing down: a force-push to
the record branch did not trigger the reviewer, so the pull request needed a close and a
reopen to get a verdict on the new head - the remedy D-016 already prescribes, now routine
for records too.

**What assumed the old order.** Nothing in the pipeline. The assumption that had to change
was the operator's: the record push had been the thing that made a release, and it no
longer is. The tag does.

## D-024 - A due figure counts commitments only, and one function decides what is due

**Decided** by Mohamed through the main agent, Dec 27, 2026, after the calendar slice
measured the Position screen's forward card against the list it opens.

**What was measured.** The card and the sheet it opens were handed the same 30 days of
lines and printed two different figures. On a window holding a 1,000 bill, a 300 savings
goal and a 2,000 salary, the card said **1,000 EGP** and the sheet said **3,300 EGP**,
under a title the card had written. The card counted the four commitments he has to meet;
the sheet summed every line it was given, so it added his salary to what he owed. A sheet
titled "due in 30 days" that counts the salary in the total is telling him he owes himself
his own salary.

**The rule.** A due figure counts commitments only: a bill, an instalment, a loan, money
owed to a person. Money coming in is not due - it is money arriving. A savings goal is not
due either: a month passing does not make him late on it, which is the whole difference
between a bill and an intention. Savings and incoming lines are still shown, under their
own headings, each with its own figure; the gap between the list and the due total stays
visible and named, and is never added into what he owes.

**One function, two readers.** `countsAsDue` in `lib/utils/position_parts.dart` is the only
place that decides what is due. `partitionDue` totals with it and the sheet groups with it,
so a figure and the list under it cannot disagree. Its switch is exhaustive on
`ForecastSource`, so a new source has to say whether it is due instead of defaulting into
the total. The answer to two numbers drifting apart is not "set both to the same value"
but "make them one figure with two readers", the same rule the allowance slice applies.

**What would have been wrong.** Editing the sheet's total down to 1,000 while leaving its
list summing everything would have made two wrong things agree with each other. The card's
own doc comment had the definition right all along; the sheet had never been given it.

**How it is proven.** `test/position_forward_list_test.dart` states the partition and the
list, and opens the sheet to read the headline against the card's figure. It goes red
against the previous sheet. `test/position_day_sheet_test.dart` holds the day sheet to the
same standard in both languages: a day carrying an expense of 250 with a fee of 10, a
transfer of 500 with a fee of 5 and an income of 100 reads 265, the sum of what it lists,
and not 765.

**For the release card, in his terms.** The forward card said 1,000 and the list it opened
said 3,300 for the same 30 days, because the list counted his salary as something he owed;
both now come from one figure.

## D-025 - A missed instalment stays reserved, and the card prints the figure the pacing paces against

**Decided** by Mohamed through the main agent, Dec 27, 2026, from the allowance table - the
first thing written from the shapes his budgets actually have, before any function.

**What the table found.** A 600 instalment fell due on the 5th and was not paid; on the 10th
the allowance counted only the 400 bill still to come, so it told him 1,400 was free when
600 of it was owed. The reason was structural: `recurringCommittedUntil` only looks forward
from today, so a bill already paid and an instalment never paid were the same nothing to it.

**Skipped and unpaid are different states, and he had already ruled on it.** On Dec 22 he
settled the debts engine: skipping an instalment moves only the date. A skipped instalment is
therefore rescheduled by definition - its date has moved - and correctly stops being this
month's commitment. An instalment that fell due and was simply not paid has not moved; it is
overdue and still owed. `recurringOverdue` reads that state from the record: paying and
skipping both advance the next date, so a series still pointing at a date that has passed has
had nothing answer it. It counts every missed occurrence, not only the first.

**It is not inferred from a date passing.** Inferring "the date passed, so he must have
skipped it" is exactly the reasoning that produced the wrong number. The two states are
different records, and the engine reads them apart.

**The card.** The Budgets card printed "left" - the allowance minus spent - and called that
available, while the pacing computed a few lines away on the same card already treated the
bills still to come as spent. Two figures on one card, one of them promising money that was
not his. The card now prints `budgetPacing(...).spendable` - the allowance minus spent minus
the bills still to be taken, including the overdue ones - with the committed bills named
beside it ("710.00 EGP left · 450.00 EGP due"). One function, three readers: the pacing, the
card, and anything else that asks what is his to spend.

**Measured.** On the seeded card: 710.00 left and 450.00 due, where the card previously said
1,160.00 left with the same 450.00 still to come out of it.

**How it is proven.** `test/budget_allowance_table_test.dart` states all seven cases - a
plain month, a carried surplus, a carried deficit, a bill already paid, an overdue instalment,
a budget carrying its subcategory's bill, and a skipped instalment whose date moved - and
reads every figure from `budgetPacing`, so the table is a test of the one function rather than
of a copy of its arithmetic. `test/budget_card_spendable_test.dart` opens the card in both
languages and reads its figure against the pacing's, and goes red against the previous card.

**For the release card, in his terms.** The Budgets card used to say what was left after
spending and called that available, while the pacing beside it already treated the unpaid
bills as spent; now both read one figure, and the bills it took out are named under it.

## D-026 - A head this size merges on a recorded PARTIAL-REVIEW, not on a green verdict

**Decided** by the main agent, Dec 27, 2026, as the working rule for the bank-reader batch,
and put to Mohamed before it is used to merge anything. If he says no, the batch waits.

**The arithmetic is what forced it.** The reviewer's own log on `85057dbf` prints the budget:
the diff is 85,463 tokens, the model ceiling is 7,000, and the effective budget is 5,500 -
the ceiling less a 1,500-token output reserve. Anything over it is pruned, and a file whose
own patch is over the remaining budget is clipped. So on a piece of real work the reviewer
reads roughly six per cent of the diff. That is not a fault of one branch: every green verdict
this project has recorded today was read at the same fraction. A green verdict has therefore
never meant "this was read", and the project has been treating it as if it did.

**The rule.** A head may merge on a recorded PARTIAL-REVIEW when all five hold:

1. the `preview` check-run is completed and successful on that exact head;
2. the "the generated code must match its source" step is green on that head;
3. the full test suite is green on that head;
4. every finding the reviewer did post is answered and dispositioned on the pull request;
5. the main agent has read the frames and the diff's own file list, not a summary of either.

The merge note says PARTIAL-REVIEW and carries the arithmetic that produced it: the diff's
token size, the budget it was measured against, and the names of the clipped files. It never
says "gate green", because that is the claim that has been untrue.

**What this is not.** It is not a lower bar and not a waiver. At this diff size the mechanical
evidence - preview, generated-code match, the full suite - is the strong signal and the
reviewer is the weak one; the rule says so out loud instead of pretending the weak one carried
the weight. A review that finds something still blocks: a finding is answered or fixed, never
merged past.

**It narrows D-018, and D-018 stays.** D-018 says a red verdict blocks the head and no
stated-read waiver applies. That stands for findings. What changes is one case: a verdict that
is red **only** for review coverage - "did not read the whole diff, N file(s) clipped" with no
finding attached - no longer blocks by itself, provided all five conditions above hold and the
merge note records the partial read. D-018's own reason was that a green line over a diff
nobody read is worth nothing; this rule does not produce that green line, it records the
partial read where anyone can see it.

**The reviewer's model must be on the record too.** On this same head the reviewer hit Groq's
daily token limit - 198,045 of 200,000 used - and fell back to `gpt-oss-20b` mid-run, which is
why the same false finding returns worded differently on each run. From now on a verdict's
notes carry the model that produced it and the remaining daily budget, so its weight is
visible without opening the log.

## The generated database is build output, like the localisations

**Ruling**, 29 December 2026, from the repo's own authority for Qirsh: `lib/database/app_database.g.dart`
leaves the tree the way `lib/l10n/app_localizations*.dart` did in #212. It is machine output of
`lib/database/tables.dart` and the database class, and in a schema round its 298 changed lines were
most of an 8,530-token diff against a 5,500-token budget - the reviewer read the generator's output
and never reached the migration, which is the part a person wrote and the part that can be wrong.

**What replaces the stored copy.** With no committed file there is nothing to drift from, so the
guard changes shape rather than strength: the gate runs `dart run build_runner build` and then
fails when `lib/database/app_database.g.dart` was not written, or was written without the accounts
table in it. That is the same arrangement the localisations already use, and the same reason: the
source is the file a person wrote.

**Every path that compiles regenerates first.** Preview, the release build and the emulator run
each run the generator before they compile - the emulator's older side included, because that side
is built from a commit that predates this change and still needs its own output. A build that
skipped the generator would not fall back to a stale schema; it would fail to compile, which is the
failure this rule prefers to a silent one.

**The record's five files are untouched.** D-007's list is the version and changelog record, not
generated output, and `lib/generated/changelog.g.dart` stays committed because it is part of what
the record says.

**If this ever weakens review, it comes back.** The test of that is simple: a schema round whose
migration goes unread by the reviewer while the gate stays green.

## D-027 - The generated record is build output, like the database and the localisations

**Ruling**, 29 December 2026, from the repo's own authority for Qirsh, approved through
the main agent at 05:03 on the same conditions as the database ruling: `lib/generated/changelog.g.dart`
leaves the tree, the gate regenerates it, and the gate fails when the output is not the record's.

**The arithmetic that forced it.** The published Arabic entries have to move to MSA - the user's
rule is no colloquial anywhere in the app, and the Changelog tab draws these entries. Three rewritten
entries measured **38,571 characters of diff**, about 23,800 tokens against the reviewer's 5,500.
The cause is this file: every bullet is one line carrying both languages,

```dart
ChangelogLine('Changed', '<English title>', '<English body>', '<Arabic title>', '<Arabic body>')
```

so rewriting one Arabic line in `CHANGELOG.md` also rewrites a 1,200-1,800 character line here. At
that cost the archive is 200+ pull requests for a change of register. The file is 324 KB of machine
text generated from a file a person wrote, which is the same shape the localisations had in #212 and
the database had in #219.

**What replaces the stored copy.** The "generated code must match its source" step in both workflows
runs `dart run tool/changelog.dart`, then fails when `lib/generated/changelog.g.dart` was not written,
when its output does not carry the record's newest version, or when running the writer changed any of
the four committed places it owns (`pubspec.yaml`, `android/app/build.gradle`, `lib/utils/app_version.dart`,
`lib/screens/settings_screen.dart`). `--check` keeps comparing those four to the record and skips the
generated record when no copy exists: with no stored copy there is nothing to drift from.

**Proof it bites.** Scratch branch `proof-drift`, run **52438614152**: the record's newest version was
changed to 1.22.21.0.999 and nothing regenerated, and the step failed with
`ERROR: the record's own outputs disagree with it:` naming `android/app/build.gradle`,
`lib/utils/app_version.dart` and `pubspec.yaml`. The branch was deleted; the run stays as the evidence.
The first attempt proved a second thing on the way: with the file untracked a fresh checkout has no
`lib/generated` directory at all, and the writer died with a `PathNotFoundException`, so the writer
creates its own directory now.

**If this ever weakens review, it comes back.** The test is simple: a record change whose generated
output is stale on a branch while the gate stays green.

## D-028 - Absence is stated, a real zero reads «لا شيء», and the three Analysis tabs answer the same way

**Ruling**, 29 December 2026, from the parent on the frames of round 2a, which caught the state this
decision exists to stop: the year tab's empty months had become bare bars carrying only a month name.
The parent's instruction was to settle the shape once, on the user's own rulings rather than on taste,
and to write it down so the next round does not answer the same question a fourth way.

**The two states are different and both are already decided.**

1. *Nothing recorded* is an absence, not a measurement. It draws no figures. It draws the subject's
   name plus one line in the app's absence ink - `onSurface` at 50%, 12px, the string
   `yearly_noDataBadge` ("No Data" / «لا توجد بيانات») or a shared successor key - so the row still
   answers what happened in that period. The year tab has done this since round 2a; the month tab
   does not yet, and today draws Income 0.00, Expenses 0.00, savings rate 0.00 and Net 0.00 on a month
   with nothing in it, which reads as the app having lost the data.
2. *A real zero inside a period that has activity* follows the user's amount ruling of 24 December
   2026 14:36 (`ingressevent-01MAM0VA5AVDR3AZ3FX46C4HBJ`, approving the recommendation): a whole amount
   drops its ".00" and a zero amount reads «لا شيء», never "0.00". `budgetsEmptyValue` is the existing
   implementation. The month tab is to be checked against this half as well, because a figure that
   nets to zero inside a month with activity is not an absence and must not be drawn as one.

**Where it applies.** All three Analysis tabs - the month tab, the year tab and Wrapped - and any
later screen that shows a period's figures. Same ink, same shape, same words for the same state.

**Wrapped.** `lib/screens/wrapped_screen.dart` has no empty branch at all: on a year with nothing
recorded it draws whatever falls out of the arithmetic. Its round begins by deciding that branch,
because every later slide inherits it.

**The test this decision is judged by.** A frame of an empty period on any of the three tabs shows no
figure, one stated line, and the same ink as the other two.

## D-029 - A release note calls a fix written only when it exists in a branch

**Decided** by Mohamed through the main agent, Dec 29, 2026, after 189's note said both
of the fixes it did not carry were "written and waiting on their own proof" when only one
of them was.

**The rule.** The "what this build does not carry" section of a note may use the word
*written* about a fix only when that fix exists in a branch. Anything else is *decided*,
*not started*, or left out of the note entirely. Silence about a known defect is honest;
a claim that a fix is written when no code exists is not.

**What happened.** 189's note named two things it did not carry - the year tab's totals
after a transaction is added, and the pay button that sits under the add button on the
Cards tab - and said both were written. The year tab's fix was written and in review
(#281). The pay button's was not: two attempts at padding were tried and reverted, and
what was settled on afterwards is a restructure that had not been built. A correction was
appended to 189's entry in both languages rather than editing the tagged text.

**Why it is the same failure as 188's.** 188's note claimed a month-tab change that had
not merged. This one claimed a fix that did not exist. Both are a published note asserting
something about the tree that the tree does not say, and both were corrected by an
appended line rather than a silent edit - a reader who saw the first note needs to see the
correction beside it.

## D-030 - A printed count never sits next to a fixed Arabic noun

**Decided** by Mohamed through the main agent on Dec 29, 2026, when batch 3 of the plural
programme landed (#285); written into this file the same evening, after the main agent found
the number had been promised and never recorded.

**The rule.** A count the app draws is an ICU plural. The selector takes the `int`, the noun
comes from the selector's branches, and the figure the reader sees is a second placeholder fed
by `Numerals.count(...)`. A key that prints `{count}` and then a fixed noun is a defect, not a
style preference: Arabic reads «٣ يوم» at three days and «١١ يوم» at eleven, where the language
has its own form for two, for a few and for many, so the sentence is wrong grammar at most
counts and the reader sees it in the one place the app is reporting his own money. A zero
branch states the absence in words, never a digit.

**Where the recipe lives.** The toolchain constraints that make a conversion work - every locale
in one commit, the selector named `count`, punctuation inside the branch, the metadata block in
both `app_en.arb` and `app_ar.arb` because the Arabic metadata wins, and CLDR's per-language
branch sets - are in `docs/ARCHITECTURE.md` under "Localisation: what a plural key costs", each
with the exact compiler error it answers. This decision records the rule and points at the
recipe rather than repeating it.

**What it cost to settle.** Nine strings were converted in batches 1 and 2 and shipped in 189
(#267, #269). Twenty-three more shipped in 190: four day counts (#285), the six strings that
refuse an account delete (#286), eleven small counts (#287), and the imported-transaction count
with the recurring subtitle (#289). Two batches were stopped by toolchain errors the architecture
section now names - one by the selector's name, one by `app_ar.arb`'s own metadata overriding the
template's.

**The test this decision is judged by.** `test/additions_round_test.dart` fails on any Arabic
string carrying an Arabic-Indic digit, so the figure can only come from `Numerals.count(...)`.
`test/plural_batch_3_test.dart` through `test/plural_batch_6_test.dart` assert the drawn Arabic
string at the counts that make the language change its noun, and `test/wrapped_plural_counts_test.dart`
does the same for Wrapped. A count converted without one of those assertions is not converted.

## D-031 - The app ships in Arabic and English only

**Decided** by Mohamed through the main agent, Dec 29, 2026, after the parity
check found the ten other locales missing 1,094 keys each.

**The rule.** The language picker offers the system default, English and Arabic.
A language in that list is a promise that every word the app draws is in it; a
locale that falls back to English for half its text breaks that promise in the
one place a reader chose it, and the app cannot keep it in ten languages.

**What went.** `app_bn.arb`, `app_de.arb`, `app_es.arb`, `app_fr.arb`,
`app_hi.arb`, `app_it.arb`, `app_ja.arb`, `app_pt.arb`, `app_ru.arb` and
`app_zh.arb`, their generated classes, and the ten entries in the onboarding
picker, in the settings name table and in
`ServiceLocalizations.supportedLanguageCodes`.

**Why not translate them.** 1,094 keys across ten locales is about 10,900
strings, and nobody asked for ten languages. The two that remain are the two
the app was written in and the two that were complete.

**What it costs.** A language added later has to be complete before it appears
in the picker, and its plural rules are written from CLDR rather than borrowed
from English.

**The test this decision is judged by.** `AppLocalizations.supportedLocales` is
`[ar, en]`; the picker lists three rows - system, English, العربية; and
`gen-l10n`'s `untranslated.json` is `{}` with nothing left to fall back to.

## D-032 - The card's small fixes gather into one line, and the line is their own words

**Decided** by Mohamed, by voice, Dec 29, 2026, relayed the same night: a short
summary line at the top level that opens to exactly what changed.

**The rule.** Fixes that do not change a screen gather into one row: a short line
saying what improved, with the count beside it, and opening it lists each fix on
its own. A new feature, or a change a reader can see, keeps its own row. The line
is generated from the fixes it covers rather than written for the card, so it
cannot claim more or less than they do; a fix no phrase sums up honestly stays a
row of its own.

**How it is generated.** Each record line may carry an `improves:` phrase - the
English one in the English half, the Arabic one in the Arabic half, and the
parser refuses a line that carries it in one language and not the other. The row
is those phrases joined (`a, b and c`; `أ، ب وج`), capitalised where the script
has case. Nothing is written for the row itself. Two phrases make a group; one is
its own row.

**What it costs.** A note writer who wants a fix grouped has to say in a few
words what it improved, in both languages. A line that carries no phrase cannot
be gathered, which is the safe direction: work is never hidden behind a summary
by omission.

**The test this decision is judged by.** `test/whats_new_grouped_fixes_test.dart`
holds the join, the one-phrase floor, the audit line that is never counted, the
feature that keeps its row, the fix with no phrase that keeps its own, and the
Arabic join with its figure; `test/tool/changelog_test.dart` refuses a phrase in
one language only and an empty phrase. The frames in the same file draw a build
with a feature and four small fixes, closed and open, in both languages.

## D-033 - A glyph that looks wrong is not a defect until the faces have been asked

**Decided** in the Wrapped round, Dec 31, 2026, after a night spent chasing a
defect that was a typeface doing its job.

**The rule.** A mark on a screen that does not read the way the eye expects is a
question, not a finding. Before it is written down as a defect, the same string
is drawn from every bundled face at the same size, and the paragraph the app
built is measured: its width, the width of the same string at a size that is
known to draw, and the glyph boxes it produced. If the shapes are the face's own
design, nothing is broken and nothing is fixed.

**Why.** The Arabic habit card's count, ٢٦, drew as two arches in the frames
harness. It looked like a fallback mark, and the round went after the weight
that would "open it up". Asking for 800 instead of 900 produced a frame
byte-identical to the one before it - Tajawal ships ExtraBold as its heaviest
file, so 900 had never synthesised anything - and drawing the digits from every
bundled face showed the arches at every weight Tajawal ships, with the codepoints
mapped to the right glyph names. It was Tajawal's own ٢ and ٦. Noto Sans Arabic,
the app's second Arabic face, draws them the familiar way, and that is the only
change that would have altered the shapes.

**What it costs.** A few minutes of rendering before a defect is filed, against
six emulator dispatches spent on a picture of a font being itself.

**The test this decision is judged by.** No automated test: the check is the
comparison itself. The evidence for the case that produced this rule is in the
Wrapped round's release, 1.22.26.0.205: the count measured 40.80 by 69.00 at 48
points with one glyph box per character and a ratio of exactly 3.69 to the same
digits at 13 points, and the bundled faces drew ٢ and ٦ the same way at Regular,
Medium, Bold and ExtraBold.

## D-034 - The app reads one clock, and only tests pin it

**Decided** on 1 January 2027, when main went red on the first day of a month.

**The rule.** The app reads the wall clock through `package:clock`'s `clock.now()`
wherever a test needs to hold the day still; a test pins the day with `withClock`
and the pinned date lives in `test/support/pinned_day.dart`, named once. No pin
exists under `lib/`, and `test/clock_seam_guard_test.dart` fails if one appears.

**Why it was needed.** The shared fixture anchors its rows to "today minus a few
days". On the 1st of a month those rows fall into the previous month while the
screens open on the current one, so 23 tests failed across 11 files on a tree
nobody had changed. Pinning the test alone does not work: the fixture and the app
each read the clock, and moving one of them only moves the disagreement. One
clock, read by both, is the fix.

**What it costs.** `clock` is a direct dependency now. It was already resolved in
the lock file as a transitive of `flutter_test`, BSD-3, so nothing new is
downloaded and no new tree arrives. In production `clock.now()` is
`DateTime.now()`: the substitution changes no behaviour, no branch and no period
logic.

**The test this decision is judged by.** `test/clock_seam_guard_test.dart` for the
pin staying out of the app, and the twelve files that were red on 1 January, which
pin the day and pass.

<<<<<<< HEAD
## D-035 - A جمعية contribution reminds him, and a late one still speaks

**Decided** on 1 January 2027, when the notification map found جمعية outside
every path the other reminder families take.

**The rule.** A circle's reminder switch starts on, and the boot pass arms the
circles with the other families. A contribution already past its due date is not
skipped to the next period: the reminder speaks at the next minute, with its own
wording, so a period he still owes gets a word rather than a silence.

**Why it was needed.** The scheduler existed and nothing armed it. A reminder was
set once, when a circle was added or edited, and never again - so a circle that
had been sitting in the app since before its last edit reminded him of nothing,
whatever its switch said. The switch also started off, which made the silence
look deliberate. The second half is the quieter fault: with no overdue branch the
next undecided period's due date is a date in the past, and a schedule set for a
past moment either fires at once with no explanation or never fires at all. A
contribution he is late on is the one worth telling him about.

**What it costs.** A circle written before the default changed still carries 0,
which the app cannot tell apart from a switch he turned off, so the v55 migration
turns it on once - and the edit sheet turns it back off. Circles added from now on
start on. Nothing else moves: the due date, the amount and the period maths are
unchanged.

**The test this decision is judged by.** `test/gam3ya_reminder_plan_test.dart`
for the moment a reminder is set for, late and not late, each case handing the
planner its own "now"; `test/gam3ya_reminder_wiring_test.dart` for the boot pass
still arming the circles; and `test/upgrade_v55_test.dart` for the one-time flip
leaving a circle's own figures alone.
=======
## D-036 - An instalment plan has its own reminder family

**Decided** on 1 January 2027, when the notification map found instalment plans
riding a family that was never theirs.

**The rule.** A plan is a `RecurringPayment` row and always was, so the
subscription scheduler carried it: its switch sat under "Recurring", its notice
arrived on the recurring channel, and its advance notice ignored the shared lead
setting. A plan has its own family now - channel `expensy_instalments`, the
`ReminderSwitches.instalments` switch with its own row in Settings, its own id
partition, and its own boot pass - and the subscription scheduler refuses a plan
outright, so one payment is never announced twice.

**Why it was needed.** Two families sharing one switch is a switch that means
nothing: turning off subscriptions silenced plans he was still paying for, and
turning them on announced both. A plan's notice also has a shape subscriptions
do not - the payment is a fixed count, it ends, and what is left to bill is a
number he can read. The advance notice now follows the same `reminderLeadDays`
as every other family with a date, instead of a hardcoded two days.

**What it costs.** One more switch in Settings, one more channel, and one more
boot pass. A plan already in the app keeps its own `reminderEnabled` value; the
family switch starts on, so a plan whose switch is on starts speaking at the
next boot rather than waiting for an edit.

**The test this decision is judged by.**
`test/instalment_reminder_plan_test.dart` for when a plan speaks, late and not
late, each case handing the planner its own "now";
`test/instalment_reminder_wiring_test.dart` for the plan staying out of the
subscription scheduler and the boot pass arming it; and
`test/settings_fields_test.dart` for the family switch round-tripping with the
other five.
>>>>>>> 184211f6 (An instalment plan has its own reminder family (#366))

## D-037 - A late payment speaks now, in every family that has a date

**Decided** on 1 January 2027, when the audit built for the reminders sheet
showed a loan reading "next 5 April" while its March payment was unpaid.

**The rule.** A reminder for a payment whose day has gone by is scheduled for the
next minute, not for the next period, and says it is late. جمعية follows it
(D-035), instalment plans follow it (D-036), and loans follow it now: the loan
scheduler plans from `loanReminderPlan`, which never lands in the past.

**Why it was needed.** The monthly arithmetic every scheduler used advanced to
the next month whenever the target moment was already behind - correct for a
recurring bill that resets, wrong for a payment he still owes, because the
notification then says nothing at all about the one thing that is late. A loan
entered before its first instalment must not read as behind: the model's
`firstInstalmentMonth` already answers that, and the plan respects it.

**What it costs.** A loan whose payment day has passed now speaks once, today,
with its own wording ("still owed"), instead of staying quiet until next month.
Nothing else moves: the amount, the day and the schedule are the model's.

**The test this decision is judged by.** `test/loan_reminder_plan_test.dart` for
the moment and the wording, late and not late, including a loan that has not
reached its first instalment; and `test/reminder_audit_test.dart`, whose loans
line now states today rather than next month.

## D-038 - A centre figure and the list behind it are the same month

**Decided** on 1 January 2027, looking at the frame the centre drew before it
went to him: the block said "4,100 more than last month" for January and the
ledger it opened was every expense ever recorded, December's included.

**The rule.** A block on the Analysis centre opens the ledger filtered to the
month on the bar: `initialFrom` is the first instant of that month and
`initialTo` the last, on top of the side and the account filter the block
already passed. The figure and its list answer the same question or the block is
a dead end that looks like an answer.

**What it costs.** Nothing the ledger could not already do - it has taken a
period since the year and card figures started opening it. The four blocks now
pass one.

**The test this decision is judged by.** `test/analysis_screen_test.dart`, "a
centre block opens the ledger on its own month": the pushed ledger's range is one
whole month, first instant to last, and no wider.

**Audit line.** The figure cards the four blocks replaced left `_income` and
`savingsRateLabel` in this screen with nothing reading them, which fails the
analyzer gate. Both went with the cards; the savings rate comes back with the
rest of the figures being re-homed off the centre, computed where it lands.

## D-030 - A file the reviewer did not read is not a reviewed file

**Ruled** by the main agent, 2 January 2027, after the review gate passed PR #420 with the note
"the review read the diff except `test/frames_analysis_ar_test.dart`". His words: a review that
skipped a file has not reviewed the change, so the gate fails on any skipped file rather than
passing with a note; if the reviewer's budget cannot cover a file, the answer is a smaller pull
request, not a green light with a footnote.

**What changes.** D-026 let a clipped review with no findings merge on a recorded
PARTIAL-REVIEW. It no longer does. The gate now fails the head in both cases that leave a file
unread: the reviewer excluded the file and said so in its footer (`FILES-SKIPPED`), or the
budget clipped its patch (`PARTIAL-REVIEW`, now a failure). The verdict names the files.

**What stays.** D-026's arithmetic - the diff's token size, the model ceiling, the effective
budget and the share read - is still printed in the verdict and the job summary, because the
number is what tells a person how much to split. Its five conditions still hold; they are no
longer sufficient on their own. A finding on the head still blocks until it is answered, and
D-018 still stands for findings.

**What it costs.** More pull requests, and each of them smaller. The reviewer's ceiling is not
raised: it is the reason a round has to be split before it opens rather than after the gate
goes red, and this decision makes the gate say so instead of the person.

**The test this decision is judged by.** The gate's own run on the pull request that carries
it: this head is two files and the reviewer reads both, so it passes; the next head that carries
a file the reviewer skips fails with that file named, which is the first thing to check after it
lands.

## D-031 - A missing review run says so, and it is not a failure

**Ruled** by the main agent, 2 January 2027: when no run names the head, the gate says "no PR
Agent run names this head" rather than publishing `failure`, because at the reviewer's quota
wall that state is ordinary and reads as a finding against the change.

**The mechanism.** GitHub's commit status has four states - error, failure, pending, success -
so the distinction is carried by `error` for "no review ran" and by `failure` for a review that
ran and found something, was clipped, or left a finding undispositioned. The verdict text names
the case either way; the state now agrees with the text instead of contradicting it.

**What it costs.** Nothing that was blocking still blocks: a head with no review is not
mergeable, because `review/pr-agent` is required and `error` is not success. What changes is
that a person reading the pull request is told the truth about why.
