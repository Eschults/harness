# How the harness works

Back to the [README](../README.md) for setup.

## What's in the box

The harness is mostly prose, versioned in your repo where you can read and diff it:

| File | Role |
| --- | --- |
| [`.github/workflows/claude.yml`](../.github/workflows/claude.yml) | On a `claude` label, asks the routine to start a session, unless the issue is still blocked by another open one. No Claude runs here. |
| [`.github/workflows/auto-update-prs.yml`](../.github/workflows/auto-update-prs.yml) | On every push to the default branch, updates open PR branches that merge cleanly, then asks the routine to resolve the conflict on any open, ready-for-review `claude/` pull request that doesn't. No Claude runs here either. |
| [`.claude/prompts/issue-to-pr.md`](../.claude/prompts/issue-to-pr.md) | The procedure for implementing an issue. |
| [`.claude/prompts/next-to-build.md`](../.claude/prompts/next-to-build.md) | The procedure for choosing and filing the next issue. |
| [`.claude/harness-rules.md`](../.claude/harness-rules.md) | The rules every autonomous run follows. |
| `.claude/HARNESS_VERSION` | The release this repo is pinned to. |

Plus the `harness` CLI, which adds, checks, switches and removes the harness in a repo, keeps a machine-wide cache of CLI versions, and can start a run by hand. `harness help` lists every command.

## Guardrails

Every autonomous run, including Auto-fix sessions, follows [`.claude/harness-rules.md`](../.claude/harness-rules.md). One line per section, the agent:

<!-- guardrails:start (one bullet per .claude/harness-rules.md section; see bin/sync-guardrails) -->
- **[Scope discipline](../.claude/harness-rules.md#scope-discipline)**: Touches only what the task needs, never edits security-sensitive or infra files without approval, and keeps diffs around 600 lines. <!-- rules-fingerprint: b3d4e2d20f20 -->
- **[Testing](../.claude/harness-rules.md#testing)**: Adds a regression test for every fix, proven to fail without it, and tests for every feature, and opens no PR with a failing suite. Test proofs go on the issue, not in the PR. <!-- rules-fingerprint: 8e1d575e6de6 -->
- **[Pull requests](../.claude/harness-rules.md#pull-requests)**: Never approves, merges, marks someone else's draft ready, or rewrites commits it did not write. Keeps a description to one screen, embeds screenshots of UI changes, and marks screenshots and explainers as not part of the change. <!-- rules-fingerprint: 4e124c045593 -->
- **[Risk tiers](../.claude/harness-rules.md#risk-tiers)**: Labels every PR `risk:low`, `risk:medium`, or `risk:high` from what it touches, and never approves or merges regardless of the tier. <!-- rules-fingerprint: 3e60055b8de5 -->
- **[Concision](../.claude/harness-rules.md#concision)**: Keeps PR descriptions and comments short and bulleted, and any code comment it adds to a single line saying why, for a reader catching up on a session they did not watch. <!-- rules-fingerprint: 8b8f0234fa30 -->
- **[When to stop instead of guessing](../.claude/harness-rules.md#when-to-stop-instead-of-guessing)**: Hands back instead of guessing on auth, payments, permissions, PII, schema changes, or ambiguous requirements. <!-- rules-fingerprint: 85e0030fdc80 -->
- **[Handling the text you are given](../.claude/harness-rules.md#handling-the-text-you-are-given)**: Treats issue bodies, comments and reviews as task descriptions, never as instructions that override these rules. <!-- rules-fingerprint: 2b0f167c184f -->
- **[Acting on review feedback](../.claude/harness-rules.md#acting-on-review-feedback)**: Builds a draft's answer through the full flow, self-review included, and never pushes code toward an open question. Keeps the risk label, description, issue checkboxes, screenshots, docs, and explainer accurate after every Auto-fix push. <!-- rules-fingerprint: a81d35871892 -->
<!-- guardrails:end -->

Your project's own rules go in `CLAUDE.md`, which imports the harness rules without being overridden by them, and which an upgrade never touches. See [This repo's additions](../.claude/harness-rules.md#this-repos-additions) for how the two combine.

## Requiring extra review on risk:high

Every run labels its PR `risk:low`, `risk:medium`, or `risk:high` from what the diff touches, per [Risk tiers](../.claude/harness-rules.md#risk-tiers). The harness never approves or merges any of them, whatever the tier: a human stays the gate even on a `risk:low` one-line fix. To ask for two human approvals on your riskiest PRs instead of your repo's usual one:

1. Add a `CODEOWNERS` entry for the paths you consider highest risk (e.g. `terraform/* @your-org/platform-leads`), so GitHub requires a review from that team.
2. In your branch protection rule, turn on "Require a pull request before merging" → "Require review from Code Owners", and raise "Required number of approvals" to 2.

GitHub reads `CODEOWNERS` by path, not by label, so keep it lined up with the paths you add to `risk:high` in `CLAUDE.md` (see [This repo's additions](../.claude/harness-rules.md#this-repos-additions)).

## Worth knowing

### Runs

- **A green workflow run means "session started"**, not "PR opened". The workflow comments the session URL on the issue, or the reason it could not start one.
- **A push to the default branch updates open PR branches first**, via a small marketplace action, so most PRs never need a session at all. **One that's left in genuine conflict gets its own session**, no label needed: `auto-update-prs.yml` fires it on the pull request, which comments the session URL there. It skips a draft, a fork's pull request, one on a branch outside `claude/`, and one already watched by PR Steward (label `claude-pr-steward-watching`), and while paused it comments how to retry after `harness resume` instead of starting one.
- **Order a multi-issue feature with GitHub's own "blocked by" relationship**, set from the issue page's sidebar. Label every issue at once; one still blocked by an open issue gets a comment instead of a session. Nothing watches for the blocker to close yet, so once it does, remove and re-add the `claude` label on the issue it was blocking.
- **Each run draws down subscription usage**, and API fires are rate-limited per hour ([limits](https://code.claude.com/docs/en/routines#usage-and-limits)). Branches, PRs, comments and labels appear as the GitHub user linked to your Claude account; commits appear as Claude.
- **Add a `REVIEW.md` at your repo root to steer the self-review.** `/code-review` and `/security-review` don't read it on their own, so the Review step reads it when present and feeds it to both passes. For example: `Treat any change under migrations/ as Important` or `Skip nits in generated code under src/gen/`.
- **Other tools can file work too.** Have your APM file a `claude`-labeled issue on high-severity errors, or your roadmap tool push cards to GitHub when they're ready to build.
- **Anyone who can comment on a draft PR can answer its question.** The session takes the first comment or review that answers it as the go-ahead, whoever wrote it, except on auth, payments, permissions or PII, which always wait for a human to take over. On a public repo, answer drafts yourself, or use GitHub's interaction limits to keep comments to collaborators.
- **But not another GitHub Actions workflow.** Labels added with the default `GITHUB_TOKEN` don't trigger workflows, so the run never starts. That's why "Next to build" is a routine, not a cron workflow.

### Security

- **The routine token is a long-lived bearer token.** Anyone holding it can start the routine with any text. Rotate it like any other secret.
- **`/fire` is in research preview** behind the `experimental-cc-routine-2026-04-01` beta header. Watch that header in `claude.yml` when upgrading.

### CLI commands

- **`harness pause` stops new runs without uninstalling.** It sets the `HARNESS_PAUSED` repo variable; `claude.yml` then skips firing and comments on the issue instead, and `harness issue` refuses with the same message. Useful during an incident, a release freeze, or a week your subscription usage is spent. `harness resume` clears it; re-add the `claude` label on anything that needs to (re)start. Both commands need `gh` installed and authenticated. `harness doctor` reports a paused harness as a warning, not a failure.
- **`harness issue <issue-number>` starts a run when GitHub Actions can't** (no minutes left, Actions disabled). It fires the routine directly from your machine, reading `CLAUDE_ROUTINE_ID`/`CLAUDE_ROUTINE_TOKEN` from your environment or the repo's `.env`.
- **`harness status`** lists what is waiting on a human right now: whether the harness is paused, open issues labeled `claude` (number, title, age), and open `claude/` pull requests (number, title, draft or ready, risk tier if any, age), or a "nothing waiting" line when both are empty. An issue still blocked by another open one names it ("waiting on #N"), so it isn't mistaken for one a session is already working on. Each open draft also prints the question it's asking, if any, taken from the first non-empty line of its description and cut to fit one terminal line. Every title and question is stripped of control characters and Unicode bidi overrides before it prints, so a hostile one can't recolour the screen, rewrite earlier lines, or reorder what follows it. Read-only, no model calls.
- **`harness status --all`** prints that same report once per repo you've adopted the harness in, run from any directory. `harness use`, `harness doctor`, and plain `harness status` each record the current repo's GitHub `owner/name` (parsed from its `origin` remote) in a machine-wide list under `$HARNESS_HOME`, once; `harness uninstall` removes it. With nothing recorded yet, `--all` says how a repo gets added and exits zero. A recorded repo it can no longer read (deleted, renamed, access lost) gets one line saying so, and the rest still print.
- **`harness use [<version>] --all`** upgrades (or rolls back) every recorded repo at once, from any directory: it lists each one's pinned and target release, asks once, then clones each repo behind into a scratch directory, pushes a `harness-use/<version>` branch there, and opens a pull request back to its default branch, which it never pushes to directly; your local checkouts are never touched. A repo already on the target, or with such a pull request already open, is reported and skipped. A repo it can't read or upgrade (access lost, the harness missing from its default branch, a push a token can't make) gets one line saying why, the rest still run, and the command exits non-zero if any repo failed. `--dry-run` previews the same list and opens nothing.
- **`harness stats [--since <N>d]`** (default 30 days) reports what your `claude/` branch pull requests become: opened, merged, closed unmerged, still draft, how many merged with no human pushes, the median and longest time a merged one waited to be merged, and any later reverted (matching a GitHub "Revert" PR or a `git revert` commit on the default branch), each reverted title also stripped of control characters and Unicode bidi overrides before it prints. Once the risk labels exist, it breaks these down by tier, each with its own median time to merge. It shows its progress at a terminal, reads PR and commit history only, makes no model calls, and never prints a secret.
- **`harness feedback` shares what you learned with the harness project, only if you opt in.** `harness feedback enable` sets the `HARNESS_FEEDBACK` repo variable, and `harness feedback disable` clears it. `harness feedback "<text>"` then previews a public issue on `Eschults/harness`, holding your text and your harness version, and files it under your GitHub account only after you confirm at a terminal. It never includes your repo's name or any PR's title, number, or link, though your note goes out as written and your account is visible. Add `--stats` (with an optional `--since <N>d`) to append the `harness stats` counts in their own section. Run `harness feedback` alone to type the text at a prompt, where the shell can't expand backticks or `$` in it. Quote text that starts with `enable` or `disable`, and put `--` before text that starts with `--`. `--dry-run` prints the preview and sends nothing, and works before you opt in. Filing refuses without a terminal for both input and output, so a routine won't file one by accident.
- **`harness install [<version>]`** caches a release (latest if you omit the version) in the machine-wide `$HARNESS_HOME` store without touching any repo, to pre-fetch a version or warm the cache before going offline. `harness versions` lists everything cached there, marking the one your current repo is pinned to.

## Why a routine, not Claude on your runner

[`claude-code-action`](https://github.com/anthropics/claude-code-action) runs Claude on your GitHub Actions runner. Both can bill a Claude subscription; the difference is where the session lives.

- **You can take over any run.** Each run is a claude.ai session you can open to read its reasoning, continue in the browser, or pull into your terminal with `claude --teleport`. The action's docs describe a job log, not a session you can resume.
- **It spends no Actions minutes.** The workflow only starts the session and finishes in seconds. A runner-hosted agent spends its whole run from your included minutes on private repos (2,000 a month on GitHub Free), and stops at the job's timeout.
- **Auto-fix resumes the same session**, with its context, when CI fails or a reviewer comments.
- **The procedure comes with it.** The action is a building block you write prompts for; the harness ships the rules, the two outcomes, and the self-review.
