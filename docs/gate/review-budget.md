# What the reviewer costs, and how many merges a day that buys

The gate's reviewer is free in money and not free in tokens. This page is the arithmetic, measured,
so a round can be sized against it instead of against how small it looks.

## The allowance

- **200,000 tokens a day** per model, on the Groq free tier the reviewer runs on. Measured from the
  provider's own refusal: `tokens per day (TPD): Limit 200000, Used 197840, Requested 6124`.
- **8,000 tokens a minute**, which is why a single large diff can also be refused on a busy minute.
- The reviewer chains three models (`gpt-oss-120b`, then `gpt-oss-20b`, then `qwen3.8-27b`), each with
  its own allowance and its own way of failing: the first refuses on tokens per day, the second
  returns an empty response at `finish_reason: length` when the answer does not fit, the third
  refuses output over 1,000 tokens a minute.
- **The window rolls.** The refusal said "try again in 28m32s", not "at midnight": budget comes back
  gradually, so waiting a few minutes can buy a small review and will not buy a large one.

## What one review costs

Measured across fifteen of the day's runs (`Tokens: N` as the reviewer prints it, which is the diff
it read):

| | tokens |
|---|---|
| average | 8,078 |
| median | 7,512 |
| smallest in the sample | 2,673 |
| largest in the sample | 15,634 |

Model attempts average **1.6 per run**: a run that falls through all three models costs its diff
three times and produces nothing. On 29 December one such run read a 4,846-token diff, was refused
by all three, and cost 14,538 tokens for no review at all.

## What a merge costs

On 29 December, by 12:50 Cairo time (10:50Z):

- **36 pull requests merged**
- **98 reviewer runs**: 74 completed, 7 failed, 17 skipped
- the first model's daily allowance gone

That is **2.7 reviewer runs per merge**, because a round is not one run: a push, a re-trigger, a
close/reopen to wake the reviewer, and a disposition comment each start one.

## The arithmetic, plainly

| diff size | reviews the 200,000 allowance buys |
|---|---|
| small Dart head (~2,900 tokens) | ~68 |
| a typical head (~8,000) | ~24 |
| an Arabic copy head (~15,000) | ~13 |

At 2.7 runs per merge that is roughly **25 merges on a day of small heads, ~9 on a day of copy
heads**, and a day that mixes both lands in between. 29 December did 36 merges and ran out in the
early afternoon, which is the ceiling being generous with small diffs and stingy with large ones.

## What this means for sizing a round

- Size in **review runs**, not in files. A nine-key Arabic plural set is one run of ~10,000 tokens;
  nine one-key pull requests are nine runs and cost more than the one large head they replaced.
- Prefer **one head per round** over several small ones. The gate's per-file ceiling is a limit on
  the diff, not on the number of heads.
- **Failures are not free.** A run that falls through all three models spends a diff three times and
  buys nothing; retrying it immediately spends the next one on the same refusal.
- When the allowance is gone, the honest move is to wait for the window to roll and to keep a
  string-only head moving, because `strings/mechanical` does not need a model at all.

## What this page is not

It is not a budget the gate enforces; nothing reads it. It is the number to look at before deciding
that a round is small, and the answer to "why is the queue quiet this afternoon".
