# Dispositions: what answers a finding, and what the answer is worth

The gate's required status stays red until every finding the reviewer posted on a head is
**dispositioned**. This page is what that means mechanically, because two heads lost a cycle
today to rules that were checked but not written down.

## What counts

Either of these, per finding:

- a **reply on the finding's own thread**, or
- **one conversation comment on the pull request that names the finding's id**.

One comment naming several ids dispositions all of them. A push that changes the code also
dispositions them the old way: a finding belongs to the head it was posted on, so a new head gets
a new review and the old finding stops counting.

## The id has to stand as its own word

The check is `token in body.replace(",", " ").split()`. An id inside backticks, inside a code
span, inside parentheses, or with a full stop attached is the same id to a reader and invisible to
the check. Write the ids bare:

```
Disposition recorded for review comments 5084576642 5084576646
```

That line passes. `` `5084576642` `` does not. On 29 December a disposition naming four ids in
backticks cost pull request 269 two cycles and a second comment; the first comment was complete
and readable and the gate saw nothing.

## What a disposition is not

The gate checks that an answer **exists**, not that it is right. A wrong finding answered with a
wrong reason passes exactly as a right finding answered with a right one does. That is deliberate:
the alternative is a machine judging an argument, which is how a gate starts refusing correct code
because it disagrees with the prose defending it.

So the quality of a disposition is the reviewer's and the owner's problem, not the gate's, and the
record of it is the pull request. When a finding is false — three heads on 29 December carried
findings their own `flutter analyze` contradicted — the answer is the evidence, quoted once, and
then the head is parked rather than re-cut to satisfy a premise that is wrong.

## The gate says what the review read, not what the reviewer claims

The reviewer's own footer can name files it did not read while the run log shows nothing clipped,
and before 29 December the gate published "the review read the whole diff" over exactly that.
Since #270 the verdict reads `excluded_files` out of the reviewer's state marker and says
`read the diff except <files>` instead. A green verdict now carries what was actually read.

That does not make a green stronger than it was. It makes the sentence true.

## The case that is not a disposition problem

A `/review` comment produces a run whose `head_sha` is the default branch, not the pull request's
head, so the gate cannot see it and publishes `no PR Agent run names this head`. This is written
down in `why-reviews-fail.md`, item 4, since 25 December — and it still cost a cycle on 29
December, because the note was read when it was written and not when it mattered. The fix is the
habit, not the paragraph: close and reopen the pull request once (D-016), which produces the
`pull_request` event run that names the head.
