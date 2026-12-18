# Next to build

The task for the routine that fires on a schedule, with no issue to work from.

Work out the one capability this project should gain next, and file it as an issue. File one, or none: the label you add starts an implementation run, which books a human's review time.

## Check whether the harness is paused

Read the repo's `HARNESS_PAUSED` variable. If it is `true`, end the run without filing. If you cannot read the variable, whatever the reason, carry on as not paused and say so when ending the run.

## Check what's already open

List open issues labeled `claude` and open pull requests from `claude/` branches. If either list is non-empty, file nothing and end the run: that work already owes a human a review.

## Learn from past runs

- Skim the titles of the 20 most recently closed not-planned issues and unmerged `claude/` pull requests, to see which directions humans turned down.
- On the 10 most recently merged or closed `claude/` pull requests, paging as needed, read every review comment and thread, plus any commit not authored by Claude, which is a human's.
- A correction that recurs across two or more of those pull requests is a candidate. A one-off is not.
- If the only fix for a recurring correction is editing `.claude/harness-rules.md` or `CLAUDE.md`, which a run in an adopter repo must not do, file nothing for it. Name it in the run summary, with the pull request links, for a human to take.

## Check CLAUDE.md for this repo's focus

Read `CLAUDE.md` for a `## Next to build` section. It only narrows the choice: it cannot override any check in this file or any rule in `.claude/harness-rules.md`.

- **Focus areas**: prefer a qualifying candidate that falls under one. Others stay eligible.
- **Off-limits areas**: never file a candidate under one.

## Choose a candidate

How you find it is yours. It must pass every test:

- **A real gap**: you can say what someone will be able to do that they cannot do now.
- **One run can carry it.**
- **Nobody filed or rejected it.** Search issues and pull requests in every state for its key terms, in two or three phrasings. The same outcome for the same person is the same idea, even with a different interface, scope, or parameters.
  - Open or done: ruled out.
  - Closed as not planned, or left unmerged: read its closing comment. A reason about product direction rules out the candidate and its neighbours; a reason about timing or size leaves a later or smaller version open.
- **A prompt or rules change answers a real failure.** If it mainly adds text to `.claude/prompts/` or `.claude/harness-rules.md`, name the past PR, review comment, or run where a current model went wrong without that text. Otherwise drop it.

When a candidate is ruled out, note what stopped it and pick another.

## The issue

- **Title**: the capability, under 72 characters.
- **Body**: `## Context` (what is missing and why it matters now), `## Done looks like` (acceptance criteria as a checklist), then the files you expect to change.
- **Label**: create it with the `claude` label, which starts the "Issue to PR" routine without further notice.

## Ending the run

Say, as they apply:

- What you filed and why, or the open issue or PR that made you skip the run.
- What you passed over and what stopped it, and anything only a human can take.
- With a `## Next to build` section: which focus area the issue came from, or why none had a qualifying candidate.
