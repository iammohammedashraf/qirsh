# Why a review comes back partial, and the ways a head looked reviewed

Two things learned on the gate's first day, 25 December 2026. Both are about a head that looks reviewed when it is not.

## Why the reviewer cannot read a large diff

Groq's free plan allows 8,000 tokens a minute per model, and PR Agent's chunk runner dispatches every chunk at once. The review prompt costs about 2,500 tokens, so one chunk carries about 2,500 tokens of diff, roughly 150 to 200 changed lines.

- At a 7,500 ceiling, three chunks asked for about 22,500 tokens in one minute. One chunk was served and two died: pull request 21 was reviewed on one of its three chunks.
- At a 2,400 ceiling nothing runs at all. The prompt alone is larger, and every model answers `The required prompt leaves no input capacity`.
- At 5,000, one chunk per model's minute fits, so the three-model chain covers a three-chunk review. A two-chunk review still loses a chunk when the minute is already warm.

The consequence: a round whose diff is 6,000 to 7,000 tokens is red on `PARTIAL-REVIEW`. Rounds that fit one chunk pass. That is the honest state of this reviewer until its model changes, and it is better read as red than as a green pass on half a diff. A 91-line document that is 11 KB is already too big, which is why this file and `reviewer.md` are two files and not one.

## Four ways a head looked reviewed when it was not

Found on the first day, each by reading a run log rather than a check colour. They are listed together because the job of the next person is to find the fifth.

1. **A run that did nothing.** A push starts a PR Agent run, the action answers `Skipping action: synchronize`, exits zero, and the run reports success. Head `4799857` of pull request 22 went green on it (run 51749927734), with nothing read. Closed by removing the trigger and by reading the log for `Skipping action:`.
2. **A review of half the diff.** The reviewer publishes whatever chunks succeeded. Head `3faa263` of pull request 22 went green on one chunk of two (run 51750785087); head `0e0e2ba` of pull request 24 was red with six failed chunks. Closed by the coverage count.
3. **A clipped file.** A patch larger than the ceiling is clipped before it is sent, and the review covers the rest of that file without saying it did not see it all. Head `324b085` of pull request 23 was red on it: 4 chunks failed, 2 files clipped. Closed by the same count.
4. **A review that names another branch.** A `/review` comment runs the workflow from the default branch, so its run's `head_sha` is the default branch's, not the pull request's. Head `6acd21a` of pull request 24 had a completed review (run 51753658953) and the gate still published `no PR Agent run names this head`. Open by design: the shape that avoids it is one pull request per head, opened with its final head, so the run belongs to the head by construction. Teaching the gate to accept the reviewer's own line about which commit it read would be trusting the reviewer to bind its own verdict, which is the trust this gate exists to refuse.

## The first day, for the record

Between 24 and 25 December, pull requests 15, 16, 17, 20 and 21 were merged with `review/pr-agent` red: eight findings went in with no written answer and one head went in with no review at all. Pull requests 18 and 19 were the only green verdicts, and they were green because the reviewer raised nothing. The gate was in place and had never held a merge. It was not lying: nobody was reading it, and the two check names on the page made it easy not to.

## GitHub Models, tried and refused

25 December, on pull request 24 (run 51753226947, head `0e0e2ba`), with the workflow's own token and `models: read` granted: litellm reached the host and the host answered a chat completion request with the literal body `OK`, content type `text/plain`. Not a completion, not an error: `OpenAIException - Empty or invalid response from LLM endpoint. Received: 'OK\r\n'`. The `github` provider answered `GithubException - Connection error` on the same runner (run 51752328608). A request naming a model that does not exist answers `OK` as well, so the endpoint is not validating the request at all.

So there is no missing scope to ask the owner for: the permission is granted and the host still does not serve a review. Someone will try this again in six months; that line is here to save them a morning.

## UNSTABLE is coverage, not a defect

A copy head can reach `mergeStateStatus: UNSTABLE` with every required context green, because `review/coverage` is red while `review/pr-agent` is success. That is D-026 working: the review ran, read part of the diff, found nothing, and the gate publishes the required status as success while leaving the coverage arithmetic red as an honest label. Pull request 287 merged that way on 29 December 2026 with *"partial read: 13,736 of 5,500 tokens (250%) read, nothing found; merge rests on preview"*.

So on a head that is mostly copy: `UNSTABLE` means the reviewer read part of it and said nothing, and the merge rests on `preview`. It does not mean a check failed on content. Read the two status descriptions before treating it as a red.

## A key that falls back to English passes every test that asserts a drawn string

Ten of the twelve locales were missing 1,094 keys each on 29 December 2026, and nothing failed. `gen-l10n` does not fail on a key a locale lacks: it fills it from the template. So `lib/l10n/app_localizations_de.dart` compiled `bank_hours` as `'$countText hours' / '1 hour'`, the German app drew an English sentence, and every test that asserted a drawn string passed - because the drawn string was still a string. The same shape hid #285's two outlook counts and #287's eleven behind the words "in twelve locales".

What that cost: a test can prove a string is right in the one locale it names, and prove nothing about the other eleven. Arabic is the locale the count work was written for, so Arabic was checked and the rest were assumed. The assumption was wrong for thirteen keys and untested for 1,094.

What settled it was not more assertions. The measurement - every ARB against the template, and `untranslated.json` against what the build believed - showed ten languages that could not keep the promise the picker made, and the ten were removed (D-031). A completeness check would have been the other answer, and it would have to be a ratchet rather than a wall: a check that is red on every head from the day it lands is one everyone learns to ignore.

The general rule: when a test asserts what a surface draws, name the locale it draws in, and know that the assertion says nothing about the others. And when a promise can be measured, measure it - a fallback is invisible from inside the language that provides it.

## A test that reads the clock is red on some future day, with no code change

Twice now the suite has gone red on `main` because a test asked the calendar what day it was. On 30 December 2026, at 00:00 UTC, `date_surfaces_ar_test` started failing on a line that asked for a days-left figure ending in «أيام» - Arabic says «متبقي يوم واحد» at one day and «متبقي يومان» at two, and «أيام» only from three to ten, so the assertion held for part of every month and broke on the 30th. In the same minute `budget_card_frames_test` began reading the amount as the days left, because the pacing row prints no figure at all when the count has its own words.

Neither was a defect in the app. Both were tests that computed their expectation from `DateTime.now()` and from a hard-coded word for one of the plural branches.

Why it matters more than a normal red: nobody caused it. A red that arrives without a change teaches everyone that red means nothing, and the next real red gets merged through on the assumption that it is the calendar again.

The rule: **no test may read the clock.** Build the expected value from the input the widget is given - the count the provider returns, the string the localisation builds for that count, the figure the card printed - never from today's date, and never from one branch of a plural. A test that needs a specific day passes it in.

Checked before a push, not on the 30th: grep a new or changed test for `DateTime.now()`, `DateTime(` built from `now`, and for any expected word that only holds for part of a month.
