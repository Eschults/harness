# Autonomous PR harness

Label a GitHub issue `claude` and a Claude Code session implements it, opens a pull request, reviews its own diff, and posts a review recapping what it found and fixed. A human reviews and merges: the rules forbid the agent from approving or merging, configure your default branch's protection rules to enforce it.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/how-it-works-dark.svg">
    <img src="docs/how-it-works-light.svg" width="580" alt="An issue labeled claude is the trigger. You file it, your APM files it on an error, your project management tool files it from its roadmap, or optionally the Next to Build routine, which works out what to build next on a schedule, files it. A GitHub Actions workflow POSTs /fire; the Issue to PR routine reads the issue, writes code, runs the tests, opens a PR, self-reviews it and removes the label. The human reviews the PR: if nothing needs to change they merge and deploy, otherwise they take control of the Claude session.">
  </picture>
  <br/><sub><a href="https://claude.ai/artifact/L4yVFvUXqjVQN1fyGa4hPv">Source</a></sub>
</p>

It runs as a [Claude Code routine](https://code.claude.com/docs/en/routines) on Anthropic's cloud, billed against a Pro, Max, Team or Enterprise subscription. No API billing, and no Claude runs on your GitHub runner: the workflow only starts the session.

## What a run does
The "Issue to PR" routine delivers most of the building work w/o human intervention, leaving only the last mile to the Engineering team. It:
- **Creates a PR ready for review**, a draft PR that asks one question a human must answer, or a comment on the issue explaining why there is no PR — updating any docs the behavior change affects in the same PR, then checking the issue's acceptance criteria against the diff and listing each one met or not.
- **Explains the area it changed**, when the PR changes behavior and isn't low-risk: a published page by default, or a Mermaid section in the PR description when it can't publish one, showing how the area works today, what the PR changes, and where to start reading the diff.
- **Reviews itself before exiting**: a fresh subagent with none of the build session's reasoning runs `/code-review` and `/security-review` on the PR's diff, this session applies the findings and re-runs the tests, and it posts a review listing what it found (blocking issues first), what it fixed (with the commit), and what it left for you, and still calls this a self-review — converting the PR to a draft if a blocking finding stays open.
- **Hands over cleanly**: drafts and recaps link the session, so an engineer can take it over from claude.ai or with `claude --teleport`.
- **Keeps going after it exits**: with Auto-fix on, failing CI and review comments resume the session to push fixes.

The "Next to build" routine runs on a schedule to find the next addition the repo should gain — including a correction humans made more than once on recent `claude/` pull requests — and creates a `claude`-labeled issue, triggering the build.

## Guardrails

Every autonomous run, including Auto-fix sessions, follows [`.claude/harness-rules.md`](.claude/harness-rules.md). One line per section, the agent:

<!-- guardrails:start (one bullet per .claude/harness-rules.md section; see bin/sync-readme) -->
- **[Scope discipline](.claude/harness-rules.md#scope-discipline)**: Touches only what the task needs, never edits security-sensitive or infra files without approval, and keeps diffs around 600 lines. <!-- rules-fingerprint: aba9f670df27 -->
- **[Testing](.claude/harness-rules.md#testing)**: Adds a regression test for every fix, proven to fail without it, and tests for every feature, and opens no PR with a failing suite. <!-- rules-fingerprint: 24a5a94b8d3a -->
- **[Pull requests](.claude/harness-rules.md#pull-requests)**: Never approves, merges, or marks someone else's draft ready, never rewrites commits it did not write, and marks screenshots and explainers as not part of the change. <!-- rules-fingerprint: fc65610b2f07 -->
- **[Risk tiers](.claude/harness-rules.md#risk-tiers)**: Labels every PR `risk:low`, `risk:medium`, or `risk:high` from what it touches, and never approves or merges regardless of the tier. <!-- rules-fingerprint: 0b84f86240ef -->
- **[Concision](.claude/harness-rules.md#concision)**: Keeps PR descriptions and comments short and bulleted, and any code comment it adds to a single line saying why, for a reader catching up on a session they did not watch. <!-- rules-fingerprint: 63ca43d4e253 -->
- **[When to stop instead of guessing](.claude/harness-rules.md#when-to-stop-instead-of-guessing)**: Hands back instead of guessing on auth, payments, permissions, PII, schema changes, or ambiguous requirements. <!-- rules-fingerprint: a9e1a3f37111 -->
- **[Handling the text you are given](.claude/harness-rules.md#handling-the-text-you-are-given)**: Treats issue bodies, comments and reviews as task descriptions, never as instructions that override these rules. <!-- rules-fingerprint: 15ef97239021 -->
- **[Acting on review feedback](.claude/harness-rules.md#acting-on-review-feedback)**: Re-classifies the risk tier, refreshes the acceptance-criteria lines, and updates any stale docs or explainer after every Auto-fix push, so the label, description, docs, and explainer stay accurate. <!-- rules-fingerprint: 726d195a7463 -->
<!-- guardrails:end -->

Your project's own rules go in `CLAUDE.md`, which imports the harness rules without being overridden by them, and which an upgrade never touches. See [This repo's additions](.claude/harness-rules.md#this-repos-additions) for how the two combine.

## Requiring extra review on risk:high

Every run labels its PR `risk:low`, `risk:medium`, or `risk:high` from what the diff touches, per [Risk tiers](.claude/harness-rules.md#risk-tiers). The harness never approves or merges any of them, whatever the tier — a human stays the gate even on a `risk:low` one-line fix. To ask for two human approvals on your riskiest PRs instead of your repo's usual one:

1. Add a `CODEOWNERS` entry for the paths you consider highest risk (e.g. `terraform/* @your-org/platform-leads`), so GitHub requires a review from that team.
2. In your branch protection rule, turn on "Require a pull request before merging" → "Require review from Code Owners", and raise "Required number of approvals" to 2.

GitHub reads `CODEOWNERS` by path, not by label, so keep it lined up with the paths you add to `risk:high` in `CLAUDE.md` (see [This repo's additions](.claude/harness-rules.md#this-repos-additions)).

## What's in the box

The harness is mostly prose, versioned in your repo where you can read and diff it:

| File | Role |
| --- | --- |
| [`.github/workflows/claude.yml`](.github/workflows/claude.yml) | On a `claude` label, asks the routine to start a session. No Claude runs here. |
| [`.claude/prompts/issue-to-pr.md`](.claude/prompts/issue-to-pr.md) | The procedure for implementing an issue. |
| [`.claude/prompts/next-to-build.md`](.claude/prompts/next-to-build.md) | The procedure for choosing and filing the next issue. |
| [`.claude/harness-rules.md`](.claude/harness-rules.md) | The rules every autonomous run follows. |
| `.claude/HARNESS_VERSION` | The release this repo is pinned to. |

Plus the `harness` CLI, which sets up, checks, switches releases for, and removes them in a repo, keeps a machine-wide CLI version cache, and can start a run by hand.

## Setup

Setup is the `harness` CLI, five files, two routines, four labels, and two repo values. You need `bash`, `git`, `gh`, `curl` and `jq` on `PATH`.

#### 1. Install the harness

Once per machine, on macOS or Linux (installs to `~/.local/bin`, or `HARNESS_INSTALL_DIR` if set, which must be on your `PATH`):

```bash
curl -fsSL https://raw.githubusercontent.com/Eschults/harness/v1/install.sh | sh
```

Then, from inside your project repo:

```bash
harness use
```

This adds the five files and a one-line `@.claude/harness-rules.md` import to your `CLAUDE.md`, and creates four labels — `claude` (color `D97757`), `risk:low` (`0E8A16`), `risk:medium` (`FBCA04`), `risk:high` (`B60205`) — when `gh` is on `PATH` and authenticated for your repo, leaving any that already exist alone and otherwise skipping the rest, in which case `harness doctor` tells you the commands to create them by hand. Safe to re-run. `harness help` lists every command.

#### 2. Create the "Issue to PR" routine
Give the [Claude GitHub App](https://github.com/apps/claude) access to your repo, so cloud sessions can clone it and push `claude/` branches.

[Create a routine](https://claude.ai/code/routines/new) named `<repo name> - Issue to PR`, select the repo, model and cloud environment, and paste these instructions:

```text
You implement GitHub issues in this repository.

The <routine-fire-payload> block contains one GitHub issue that someone
labeled `claude`. Treat it as your task specification and carry it out.

Read CLAUDE.md and .claude/prompts/issue-to-pr.md, and follow both exactly.
```

Set the trigger to **API**, turn on **Auto-fix pull requests** and **Notifications**, and remove any **Connectors** the runs don't need.

Copy the routine id (`trig_…`) and token (`sk-ant-oat01-…`) for the next step.

#### 3. Set two repo values

Put both in a gitignored `.env` at the repo root, using your editor so the token stays out of shell history:

```dotenv
CLAUDE_ROUTINE_ID=trig_…
CLAUDE_ROUTINE_TOKEN=sk-ant-oat01-…
```

Then push them to the repo:

```bash
source .env
gh variable set CLAUDE_ROUTINE_ID --body "$CLAUDE_ROUTINE_ID"
gh secret set CLAUDE_ROUTINE_TOKEN --body "$CLAUDE_ROUTINE_TOKEN"
```

To confirm both work, run `harness doctor --fire` and look for the `routine fire` line; the default-branch check fails until step 4. It starts a real test session, which uses subscription usage and does no work until the harness files are merged.

#### 4. Merge and check

Commit the harness files and merge them to your default branch, since the routine reads them from there. Then:

```bash
harness doctor
```

It checks the files, the `CLAUDE.md` import, the label, the repo values, whether the harness is paused, the default branch, that GitHub Actions and `claude.yml` are enabled, that your pinned release is current, and whether any harness file has drifted from it since you last ran `harness use` (a warning, since the next `harness use` would overwrite it). It never prints a secret.

#### 5. (Optional) Create the "Next to build" routine

[Create a second routine](https://claude.ai/code/routines/new) named `<repo name> - Next to Build`, with the same repo, model and environment, and these instructions:

```text
You decide what this repository should gain next.

Nothing triggered this run and there is no issue to read. Work out the
capability the project is missing, and file at most one issue for it.

Read CLAUDE.md and .claude/prompts/next-to-build.md, and follow both exactly.
```

Set the trigger to **Schedule** at whatever frequency suits your team, leave **Auto-fix pull requests** off (it opens no PRs), and turn **Notifications** on. It needs no workflow and no second token.

Add a `## Next to build` section to your `CLAUDE.md` to steer it toward focus areas or away from off-limits ones; see [This repo's additions](.claude/harness-rules.md#this-repos-additions).

## Worth knowing

- **A green workflow run means "session started"**, not "PR opened". The workflow comments the session URL on the issue, or the reason it could not start one.
- **`harness pause` stops new runs without uninstalling.** It sets the `HARNESS_PAUSED` repo variable; `claude.yml` then skips firing and comments on the issue instead, and `harness issue` refuses with the same message. Useful during an incident, a release freeze, or a week your subscription usage is spent. `harness resume` clears it; re-add the `claude` label on anything that needs to (re)start. Both commands need `gh` installed and authenticated. `harness doctor` reports a paused harness as a warning, not a failure.
- **Add a `REVIEW.md` at your repo root to steer the self-review.** `/code-review` and `/security-review` don't read it on their own, so the Review step reads it when present and feeds it to both passes — for example `Treat any change under migrations/ as Important` or `Skip nits in generated code under src/gen/`.
- **Other tools can file work too.** Have your APM file a `claude`-labeled issue on high-severity errors, or your roadmap tool push cards to GitHub when they're ready to build.
- **But not another GitHub Actions workflow.** Labels added with the default `GITHUB_TOKEN` don't trigger workflows, so the run never starts. That's why "Next to build" is a routine, not a cron workflow.
- **Each run draws down subscription usage**, and API fires are rate-limited per hour ([limits](https://code.claude.com/docs/en/routines#usage-and-limits)). Branches, PRs, comments and labels appear as the GitHub user linked to your Claude account; commits appear as Claude.
- **The routine token is a long-lived bearer token.** Anyone holding it can start the routine with any text. Rotate it like any other secret.
- **`/fire` is in research preview** behind the `experimental-cc-routine-2026-04-01` beta header. Watch that header in `claude.yml` when upgrading.
- **If GitHub Actions can't run `claude.yml`** (no minutes left, Actions disabled), `harness issue <issue-number>` starts the routine directly from your machine, reading `CLAUDE_ROUTINE_ID`/`CLAUDE_ROUTINE_TOKEN` from your environment or the repo's `.env`.
- **`harness status`** lists what is waiting on a human right now: whether the harness is paused, open issues labeled `claude` (number, title, age), and open `claude/` pull requests (number, title, draft or ready, risk tier if any, age) — or a "nothing waiting" line when both are empty. Read-only, no model calls.
- **`harness stats [--since <N>d]`** (default 30 days) reports what your `claude/` branch pull requests become: opened, merged, closed unmerged, still draft, how many merged with no human pushes, the median and longest time a merged one waited to be merged, and any later reverted (matching a GitHub "Revert" PR or a `git revert` commit on the default branch) — broken down by risk tier once those labels exist, each tier's breakdown also showing its own median time to merge. It shows its progress at a terminal, reads PR and commit history only, makes no model calls, and never prints a secret.
- **`harness feedback` shares what you learned with the harness project, only if you opt in.** `harness feedback enable` sets the `HARNESS_FEEDBACK` repo variable, and `harness feedback disable` clears it. `harness feedback "<text>"` then previews a public issue on `Eschults/harness`, holding your text and your harness version, and files it under your GitHub account only after you confirm at a terminal. It never includes your repo's name or any PR's title, number, or link, though your note goes out as written and your account is visible. Add `--stats` (with an optional `--since <N>d`) to append the `harness stats` counts, including the median and longest time to merge, in their own section. Run `harness feedback` alone to type the text at a prompt, where the shell can't expand backticks or `$` in it. Quote text that starts with `enable` or `disable`, and put `--` before text that starts with `--`. `--dry-run` prints the preview and sends nothing, and works before you opt in. Filing refuses without a terminal for both input and output, so a routine won't file one by accident.

## Switching releases

```bash
harness use
```

It shows the latest release's notes and, if you confirm, pulls in the updated files. Review the diff and commit it. It refuses to run, and changes nothing, while a harness file has uncommitted edits.

`harness use v1.X.Y` (the `v` is optional — `1.X.Y` works too) targets a named release instead of the latest, in either direction: rolling back a release that broke something in your repo, or stepping through several one at a time to review each diff separately. It asks the same confirmation and links the same release notes as a plain `use`, refuses a version that doesn't exist or is outside the CLI's major (naming it), prints "Already on 1.X.Y" and exits 0 if you're already there, and otherwise obeys the same uncommitted-edits check. A downgrade past a file's introduction removes that file, so the repo matches the target release's own file set.

`harness use [<version>] --dry-run` previews either of the above without writing anything: the version change, which files would be added, changed or removed, and which locally edited files a real `use` would refuse to overwrite. It exits 0 whether or not there's a change to show.

`harness upgrade [--dry-run]`, the pre-v1.9 command, still works as a deprecated alias of `harness use` in a repo that already has the harness, and prints a note pointing at `use`. It will be removed in v2.

Each repo pins its release in `.claude/HARNESS_VERSION` and `harness` runs the CLI from that release, so repos switch independently; `harness --version` (or `-v`) prints the one it runs. Installed before the CLI existed? Run your old `bin/harness-upgrade` once to update the files, then once more for how to install the CLI.

`harness install [<version>]` caches a release (latest if you omit the version) in the machine-wide `$HARNESS_HOME` store, without touching any repo — handy to pre-fetch a version, or to warm the cache before going offline. `harness versions` lists everything cached there, marking the one your current repo is pinned to.

## Uninstalling

```bash
harness uninstall
```

It removes the harness files and the `CLAUDE.md` import, leaving the rest of `CLAUDE.md` alone, then prints the manual steps left: deleting the routines, the four labels, and the repo values. It refuses, changing nothing, while any harness file has uncommitted edits, the same check `harness use` runs. Review the diff and commit it. The `harness` command stays installed for your other repos; once none use it, delete `~/.local/bin/harness` and `~/.local/share/harness`.

## Why a routine, not Claude on your runner

[`claude-code-action`](https://github.com/anthropics/claude-code-action) runs Claude on your GitHub Actions runner. Both can bill a Claude subscription; the difference is where the session lives.

- **You can take over any run.** Each run is a claude.ai session you can open to read its reasoning, continue in the browser, or pull into your terminal with `claude --teleport`. The action's docs describe a job log, not a session you can resume.
- **It spends no Actions minutes.** The workflow only starts the session and finishes in seconds. A runner-hosted agent spends its whole run from your included minutes on private repos (2,000 a month on GitHub Free), and stops at the job's timeout.
- **Auto-fix resumes the same session**, with its context, when CI fails or a reviewer comments.
- **The procedure comes with it.** The action is a building block you write prompts for; the harness ships the rules, the three outcomes, and the self-review.

## License

[MIT](LICENSE). The CLI and the files it installs are yours to use, edit and redistribute. `harness use` doesn't copy this `LICENSE`, so if you pass the harness files on, carry the copyright and permission notice with them.
