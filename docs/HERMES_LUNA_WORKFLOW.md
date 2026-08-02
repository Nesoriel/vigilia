# Luna + Hermes Agent workflow

This document describes the recommended way to let the `Luna` Hermes profile test and improve Vigilia without turning Luna's global personality into a project-specific prompt.

## Why the repository is structured this way

Hermes Agent automatically discovers project context files. A root `AGENTS.md` is loaded when Hermes starts in the repository, so stable architecture, safety, testing, and contribution rules live there. Skills remain on-demand procedural knowledge, while Kanban stores durable task state and comments. Git worktrees isolate concurrent or experimental edits.

The repository intentionally does not include `.hermes.md`: Hermes gives it higher priority than `AGENTS.md`, which would shadow the more broadly compatible project context file.

## Recommended first run

Clone the repository on the CachyOS laptop and start Hermes from its root:

```bash
git clone https://github.com/Nesoriel/vigilia.git
cd vigilia
hermes -p Luna doctor
hermes -p Luna -w \
  -s github-auth \
  -s github-pr-workflow \
  -s github-code-review
```

`-p Luna` selects the Luna profile without changing the sticky default. `-w` creates an isolated git worktree and branch. The three skills are loaded only for this session.

Suggested first instruction:

```text
Read AGENTS.md and docs/TESTING.md. Work from the hardware acceptance-test issue.
First inspect the repository and current machine, then run the static checks.
Do not change code until you have recorded the baseline and identified a reproducible problem.
Use a focused branch and open a pull request for each coherent change.
```

Do not launch with `--ignore-rules`; that disables the project context. Do not use `--yolo` for physical-device testing.

## Durable work with Kanban

A dedicated board is appropriate because the work spans real hardware, may be interrupted, needs human observations, and should survive Luna restarts. This is exactly the class of work Hermes Kanban is designed for.

Create and select a project-specific board:

```bash
hermes -p Luna kanban boards create vigilia \
  --name "Vigilia" \
  --description "Hardware testing and iterative development for Nesoriel/vigilia" \
  --switch
```

Create the first task in a preserved git worktree rather than an ephemeral scratch directory:

```bash
hermes -p Luna kanban --board vigilia create \
  "Run baseline hardware acceptance test" \
  --assignee Luna \
  --workspace worktree \
  --priority 1 \
  --max-runtime 2h \
  --max-retries 1 \
  --skill kanban-worker \
  --skill github-auth \
  --skill github-pr-workflow \
  --skill github-code-review \
  --body "Read AGENTS.md and docs/TESTING.md. Run static verification, install on the CachyOS laptop, test camera motion, AC disconnect/reconnect, lock lifecycle, notification failure, and evidence collection. Record exact results and blockers. Do not claim success without observable evidence."
```

Kanban workers are dispatched by the Hermes gateway by default. Verify the Luna gateway before expecting the task to start:

```bash
hermes -p Luna gateway status
hermes -p Luna gateway start
hermes -p Luna kanban --board vigilia dispatch --dry-run
```

If the gateway is intentionally not running, the task remains durable but will not execute automatically; use the interactive worktree workflow instead. Do not run the deprecated standalone Kanban daemon alongside the gateway.

Use the dashboard to observe progress and comments:

```bash
hermes -p Luna dashboard
```

For coding tasks, keep using `--workspace worktree`. Hermes scratch workspaces are disposable after completion and are better suited to temporary research, not repository changes that must remain reviewable.

## Task decomposition

Do not create several implementation tasks before the baseline exists. Recommended order:

1. Baseline static and hardware acceptance test.
2. Reproduce and isolate each failure.
3. Create one child task per independent defect.
4. Implement each fix in its own worktree and pull request.
5. Review results against the original acceptance case.
6. Update docs only after behavior is verified.

Examples of valid follow-up tasks:

- Fix AC adapter discovery on the tested ASUS laptop.
- Prevent duplicate motion notifications for one event.
- Queue ntfy alerts during network loss and replay them after reconnect.
- Improve install rollback when Motion configuration validation fails.

"Improve Vigilia" is not a sufficiently bounded implementation task.

## Handoff protocol

Kanban comments are the durable inter-agent and human protocol. Every run should leave a concise comment containing:

- current commit and branch;
- commands executed;
- observed result;
- files or logs produced;
- blocker, if any;
- exact next action.

Mark a task complete only when the acceptance criteria are satisfied and the pull request or artifact is linked. Completion metadata should summarize changed files, verification commands, dependencies, residual risks, and retry notes. If the result depends on the user physically unplugging the charger, keep the task blocked with that explicit request rather than guessing.

## Optional reusable skill bundle

If these skills are installed for Luna, group them to reduce repetitive startup commands:

```bash
hermes -p Luna bundles create vigilia-dev \
  --skill github-auth \
  --skill github-code-review \
  --skill github-pr-workflow \
  --description "Vigilia development, review, and PR workflow" \
  --instruction "Always follow the repository AGENTS.md and docs/TESTING.md. Establish evidence before editing and keep hardware changes in focused pull requests."
```

Then start a session from the repository with:

```bash
hermes -p Luna -w -s vigilia-dev
```

## Official Hermes references

- Context files: <https://github.com/NousResearch/hermes-agent/blob/main/website/docs/user-guide/features/context-files.md>
- Kanban: <https://github.com/NousResearch/hermes-agent/blob/main/website/docs/user-guide/features/kanban.md>
- Git worktrees: <https://github.com/NousResearch/hermes-agent/blob/main/website/docs/user-guide/git-worktrees.md>
- Skills system: <https://github.com/NousResearch/hermes-agent/blob/main/website/docs/user-guide/features/skills.md>
- CLI reference: <https://github.com/NousResearch/hermes-agent/blob/main/website/docs/reference/cli-commands.md>
