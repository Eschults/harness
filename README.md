# Autonomous PR harness

Label a GitHub issue `claude` and a Claude Code session implements it, opens a pull request, reviews its own diff, and posts a review recapping what it found and fixed. A human reviews and merges: the rules forbid the agent from approving or merging, and your default branch's protection rules should enforce it.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/how-it-works-dark.svg">
    <img src="docs/how-it-works-light.svg" width="580" alt="An issue labeled claude is the trigger. You file it, your APM files it on an error, your project management tool files it from its roadmap, or optionally the Next to Build routine, which works out what to build next on a schedule, files it. A GitHub Actions workflow POSTs /fire; the Issue to PR routine reads the issue, writes code, runs the tests, opens a PR, self-reviews it and removes the label. The human reviews the PR: if nothing needs to change they merge and deploy, otherwise they take control of the Claude session.">
  </picture>
  <br/><sub><a href="https://claude.ai/artifact/L4yVFvUXqjVQN1fyGa4hPv">Source</a></sub>
</p>

It runs as a [Claude Code routine](https://code.claude.com/docs/en/routines) on Anthropic's cloud, billed against a Pro, Max, Team or Enterprise subscription. No API billing, and no Claude runs on your GitHub runner: the workflow only starts the session.

## Setup

Setup is the `harness` CLI, six files, two routines, four labels, and two repo values. You need `bash`, `git`, `gh`, `curl` and `jq` on `PATH`.

#### 1. Install the harness

Install the `harness` launcher once per machine, on macOS or Linux. It goes to `~/.local/bin`, or `HARNESS_INSTALL_DIR` if set, which must be on your `PATH`:

```bash
curl -fsSL https://raw.githubusercontent.com/Eschults/harness/v1/install.sh | sh
```

Then, from inside your project repo, add the harness at the latest release:

```bash
harness use
```

This adds the six files and a one-line `@.claude/harness-rules.md` import to your `CLAUDE.md`. When `gh` is authenticated for your repo, it also creates four labels: `claude` (color `D97757`), `risk:low` (`0E8A16`), `risk:medium` (`FBCA04`) and `risk:high` (`B60205`). Otherwise `harness doctor` prints the commands to create them later by hand. Safe to re-run.

It pins the release in `.claude/HARNESS_VERSION`, downloads that release's CLI to `~/.local/share/harness/<version>/harness`, and updates the launcher to the latest. The cache folder is shared by all your repos, and the launcher runs whichever version a repo is pinned to. Set `HARNESS_HOME` to move the cache; it otherwise follows `XDG_DATA_HOME` when set.

Run `harness help` to list all available commands.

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

It checks the files, the `CLAUDE.md` import, the labels, the repo values, whether the harness is paused, the default branch, that GitHub Actions and `claude.yml` are enabled, that your pinned release is current, and whether any harness file has drifted from it. It never prints a secret.

#### 5. (Optional) Create the "Next to build" routine

[Create a second routine](https://claude.ai/code/routines/new) named `<repo name> - Next to Build`, with the same repo, model and environment, and these instructions:

```text
You decide what this repository should gain next.

Nothing triggered this run and there is no issue to read. Work out the
capability the project is missing, and file at most one issue for it.

Read CLAUDE.md and .claude/prompts/next-to-build.md, and follow both exactly.
```

Set the trigger to **Schedule** at whatever frequency suits your team, leave **Auto-fix pull requests** off (it opens no PRs), and turn **Notifications** on. It needs no workflow and no second token.

Three optional sections in your `CLAUDE.md` make runs better; see [This repo's additions](.claude/harness-rules.md#this-repos-additions) for examples:

- `## Next to build`: the goal or focus areas to aim for, and the off-limits ones.
- `## Production data`: how to get a dump or an analytics export, so ideas come from what people really do. Remove personal data from it first.
- `## Screenshots`: how to get images of your UI. Cloud sessions run on Linux, so an iOS app needs a CI workflow on a Mac.

## What a run does

- **Waits its turn** when the issue is still blocked by another open one (GitHub's own "blocked by" relationship): no session starts, and a comment names what it's waiting for. Plan a feature as ordered issues, label them all, and each starts once its blocker closes and you re-add the label.
- **Resolves a merge conflict it didn't cause**, without being asked: a push to the default branch first updates open PR branches that merge cleanly, then starts a session on any open, ready-for-review `claude/` pull request still left in conflict, which merges the default branch in and pushes, commenting the session URL on that pull request.
- **Opens a PR ready for review**, with a description that fits on one screen, embedded screenshots of UI changes, and the docs it affects updated. It ticks the acceptance criteria it met on the issue, and puts the evidence in a comment there.
- **Or opens a draft PR asking one question** when it can't finish without a human. Answer on the PR and the same session picks up from there. When there is nothing to change, for example because the work already exists, the draft explains why and asks you to close it.
- **Publishes an explainer page** (a Claude artifact) for behavior changes that aren't low-risk, opening with a plain-language TL;DR and a before/after example, then how the area works today, what the PR changes, and where to start reading the diff. It is laid out for scanning, per Nielsen Norman Group's guidelines. When it can't publish one, it puts a Mermaid diagram in the PR description instead.
- **Reviews itself** with a fresh subagent running `/code-review` and `/security-review`, then posts what it found, fixed and left for you. A blocking finding it can't fix turns the PR back into a draft.
- **Hands over cleanly**: you can take over any run from claude.ai or with `claude --teleport`.
- **Keeps going after it exits**: with Auto-fix on, failing CI and review comments resume the session.

The optional "Next to build" routine runs on a schedule, works out what the people who use the project need most, from production data when it can, and files it as a `claude`-labeled issue.

Every run follows [`.claude/harness-rules.md`](.claude/harness-rules.md): it never approves or merges, labels each PR with a risk tier, and stops to ask instead of guessing on auth, payments, PII or schema changes. Your own rules go in `CLAUDE.md`.

<a name="guardrails"></a><a name="requiring-extra-review-on-riskhigh"></a><a name="whats-in-the-box"></a><a name="worth-knowing"></a><a name="why-a-routine-not-claude-on-your-runner"></a>More in [How the harness works](docs/how-it-works.md): the guardrails, requiring two approvals on `risk:high`, the files it installs, CLI commands like `harness pause` and `harness status`, and why it runs as a routine rather than on your runner.

## Switching releases

```bash
harness use
```

It shows the latest release's notes and, if you confirm, pulls in the updated files. Review the diff and commit it. It refuses to run, and changes nothing, while a harness file has uncommitted edits.

`harness use v1.X.Y` (or `1.X.Y`) targets a named release instead of the latest, in either direction: to roll back a release that broke something, or to step through several one at a time. It prints "Already on 1.X.Y" if you're there, and refuses a version that doesn't exist or is outside the CLI's major. A downgrade past a file's introduction removes that file.

`harness use [<version>] --dry-run` previews the change without writing anything: which files would be added, changed or removed, and which locally edited files a real `use` would refuse to overwrite.

`harness use [<version>] --all`, run from any directory, upgrades every repo you've adopted the harness in at once: it lists each recorded repo's pinned and target release, asks once, then opens one pull request per repo that's behind, onto a fresh `harness-use/<version>` branch. It never touches a local checkout and never pushes to a repo's default branch; it configures `gh` as your global git credential helper (`gh auth setup-git`) the first time it needs to push, so a clone-and-push can authenticate without one. A repo already on the target, or with such a pull request already open, is reported and left alone; a repo it can't read or upgrade gets one line saying why while the rest still run, and the command exits non-zero if any did. Add `--dry-run` to preview the same list without opening anything.

Each repo pins its release in `.claude/HARNESS_VERSION`, and `harness` runs the CLI from that release, so repos switch independently. `harness --version` prints the one it runs. `harness upgrade` is a deprecated alias of `harness use`, removed in v2. Installed before the CLI existed? Run your old `bin/harness-upgrade` once to update the files, then once more for how to install the CLI.

## Uninstalling

```bash
harness uninstall
```

It removes the harness files and the `CLAUDE.md` import, leaving the rest of `CLAUDE.md` alone, then prints the manual steps left: deleting the routines, the four labels, and the repo values. Like `harness use`, it refuses while any harness file has uncommitted edits. Review the diff and commit it. The `harness` command stays installed for your other repos; once none use it, delete `~/.local/bin/harness` and `~/.local/share/harness`.

## License

[MIT](LICENSE). The CLI and the files it installs are yours to use, edit and redistribute. `harness use` doesn't copy this `LICENSE`, so if you pass the harness files on, carry the copyright and permission notice with them.

Read more in [How the harness works](docs/how-it-works.md).
