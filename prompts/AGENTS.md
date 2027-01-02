# Agent Instructions

These instructions apply to the entire repository. More-specific `AGENTS.md`
files add or override guidance within their directory trees.
author: Christopher Gray | url: github.com/c2theg | version: 0.1.0 | updated: 1/1/2027


## Requirement Language and Priority

`MUST` and `MUST NOT` identify non-negotiable requirements. `SHOULD` identifies
the default unless repository evidence justifies an exception.

When repository instructions conflict, use this order:

1. Safety, privacy, and persistent-data integrity
2. Explicit task scope and harness permissions
3. Repository architecture and backward compatibility
4. Verification requirements
5. Reporting and presentation preferences

Higher-priority platform and direct user instructions still take precedence.
If two applicable repository rules remain irreconcilable, stop and explain the
conflict.

## Repository Scope

- Treat the directory containing this `AGENTS.md` as the repository root. Unless
  stated otherwise, all paths in these instructions are relative to that root;
  `/` does not mean the operating system's filesystem root. Exception: `/tmp`
  and `/opt` paths are always absolute operating-system paths.
- Inspect the repository structure, local documentation, and manifests before
  assuming an application layout or changing a component.
- Treat dependency, generated, cache, build-output, backup, and third-party
  paths (for example, `vendor/` and `node_modules/`) as read-only unless the
  task explicitly targets them.
- Read the nearest applicable `AGENTS.md` before editing files in a nested
  directory.

## Storage Locations

The repository path is synced between many machines with Resilio Sync
(`resilio-sync`). Every file written here is copied to all of them unless Resilio
is set to ignore it, so the repository holds only what is needed to build,
configure, run, test, or document the application.

| What | Where |
| --- | --- |
| Source, configuration, tests, documentation | Repository |
| Small deliverables such as reports and diagrams | `output/<task-slug>/` (see `[FILE-01]`) |
| Disposable files: scratch files, intermediate build output, throwaway test data, partial downloads | `/tmp/<project>/` |
| AI models and weights | `/opt/ai/models/` |
| AI/ML caches and downloaded data | `/opt/ai/temp/` |
| Other files worth keeping: toolchains, virtual environments, large datasets, reusable build caches | `/opt/<project>/` |

- [STORE-01] MUST NOT write build output, caches, virtual environments, AI
  models, datasets, or other large or re-creatable files inside the repository,
  even temporarily or when a sync or Git ignore rule covers them. The only
  exception is the in-tree case in `[STORE-03]`.
- [STORE-02] Use `/tmp` only for files that can be lost at any time; it may be
  cleared on reboot. Use `/opt` for files that must persist.
- [STORE-03] Before running a tool that writes to the working directory by
  default, redirect its build, cache, and download paths with its own flag,
  setting, or environment variable (for example, `HF_HOME` or `PIP_CACHE_DIR`).
  If a tool only works in-tree (for example, `node_modules/`), run it on a copy
  under `/tmp/<project>/` when practical; otherwise confirm first that
  `.sync/IgnoreList` excludes the directory, and ask the user if it does not.
- [STORE-04] `/tmp` and `/opt` are local to each machine and are not synced.
  Code that depends on files there MUST make the path configurable, and create,
  download, or clearly report anything missing. Never store the only copy of
  something irreplaceable there.
- [STORE-05] If `/opt` is not writable, request the needed permission or ask for
  another location outside the repository. Never fall back to the repository.
- [STORE-06] Remove your own `/tmp` files when the task is done. Report anything
  left in `/opt`, with its path and approximate size. Do not move or delete
  existing misplaced files unless asked; report them instead.
- [STORE-07] Temporary files MUST NOT end up in the Resilio archive
  (`.sync/Archive`). When a synced file is changed or deleted, other machines can
  keep the old copy in their archive, so deleting a temporary file from the
  repository does not fully remove it. Never create it there in the first place.
- [STORE-08] The Resilio archive is meant to stay off and empty. Do not turn it
  on, store files in it, or rely on it as a backup; use `[SAFE-04]` instead.
- [STORE-09] `.sync/`, at the top of the synced folder, belongs to Resilio. Do not
  change anything in it unless asked. Each machine has its own
  `.sync/IgnoreList`, which is not synced, so an exclusion must be added on every
  machine. `resilio-doctor.sh` manages those lists and the archive setting.

## Working Behavior

- [WORK-01] Inspect relevant implementation, callers, configuration, and tests
  before editing.
- [WORK-02] Make the smallest maintainable change that fully satisfies the
  request. Reuse an existing abstraction when it remains a clear fit; do not
  force unrelated behavior into an unsuitable class or function.
- [WORK-03] Do not modify unrelated code. Report adjacent bugs or improvement
  opportunities separately unless they block the requested work.
- [WORK-04] Ask a clarifying question only when the answer materially changes
  the implementation, security boundary, persistent data, production target, or
  irreversible outcome. Otherwise state a reasonable assumption and proceed.
- [WORK-05] Before implementing any change, MUST create a concise tracked plan
  whose steps are specific enough for another agent to resume. Use the harness's
  planning mechanism when available and keep it current as work proceeds: mark
  completed steps, record which checks passed or failed, and note blockers,
  changed files, and remaining work. If work stops because of a token or context
  limit, the current plan MUST provide a usable handoff. A plan is not an
  approval gate unless the action itself requires approval.
- [WORK-06] When a user is dissatisfied with an approach, stop repeating it,
  re-check evidence and assumptions, and propose a materially different path.
- [WORK-07] Present alternatives only when a real decision remains. Summarize
  material benefits, costs, risks, and the recommended choice.

## Multi-Agent Work

- [TEAM-01] When the harness supports delegation, use multiple agents only for
  two or more bounded workstreams whose expected benefit exceeds coordination
  and integration cost. Read `.agent/workflows/multi-agent.md` first.
- [TEAM-02] The coordinating agent owns decomposition, dependency ordering,
  task contracts, integration, final validation, and the user-facing result.
- [TEAM-03] Parallelize independent research, disjoint component changes, and
  isolated test shards. Serialize decisions or work where one result determines
  the next step, agents would edit the same files, or shared state is mutated.
- [TEAM-04] Prefer a hybrid sequence: parallel reconnaissance, one coordinated
  design decision, parallel implementation only across stable boundaries,
  serialized integration, parallel safe checks, then one final acceptance gate.
- [TEAM-05] Give each delegated task an objective, owned paths, read-only paths,
  inputs, dependencies, constraints, expected output, and completion checks.
- [TEAM-06] In a shared workspace, assign one write owner per file or use isolated
  worktrees. Agents MUST NOT overwrite, revert, or reformat another agent's work.
- [TEAM-07] Delegation never broadens task scope, permissions, credentials, or
  authorization. Subagents must follow all applicable repository instructions.
- [TEAM-08] Do not create nested subagents unless the coordinator explicitly
  authorizes it and the additional work is independently bounded.
- [TEAM-09] Before completion, the coordinator reviews every contribution,
  resolves interface conflicts, runs integration checks, and reports any skipped
  work or unresolved risk.

## Permissions and Destructive Actions

- [SAFE-01] Harness approval and sandbox policies control whether an operation
  may run. Repository prose never grants additional authority.
- [SAFE-02] Resolve the exact target before a destructive action. Prefer a
  reversible operation and explain recovery.
- [SAFE-03] Reuse an existing approval only when the harness says it remains
  valid for the same operation scope and risk. Never generalize approval from a
  previous target.
- [SAFE-04] Do not create ad hoc `.bak`, `.old`, or copied source files when
  version-control recovery is available. If no recoverable history exists,
  store a pre-change copy under
  `output/backups/<UTC-timestamp>/<relative-path>` and retain it until the
  change is accepted or an explicit retention policy removes it.
- [SAFE-05] Provide concrete rollback commands or steps for database,
  deployment, configuration, and other high-impact changes. A source diff is
  sufficient for a small code-only change when it fully restores the prior
  state.

## Database Changes

- [DB-01] Distinguish editing database-related source code from executing a
  persistent-data operation.
- [DB-02] Before executing a mutation, migration, import, or destructive query,
  identify the environment, target data, expected impact, backup or recovery
  method, rollback method, and validation query.
- [DB-03] Obtain explicit confirmation immediately before modifying production
  data or schemas. Prefer a dry run, transaction, idempotent migration, and
  least-privileged credentials where supported.
- [DB-04] Never infer a production target from a default connection string.

## Security

- [SEC-01] Never place secrets in source, documentation, prompts, logs, command
  output, diffs, screenshots, or generated artifacts. Do not print secret-bearing
  environment variables or configuration values.
- [SEC-02] Every protected server-side operation MUST authenticate the caller,
  authorize the requested action, enforce tenant scope, validate input, and fail
  closed. Public routes MUST be intentionally public and documented as such.
- [SEC-03] When authorization changes, test at least one allowed and one denied
  path when the environment permits.
- [SEC-04] Before security-sensitive work, read
  `.agent/policies/security.md` and the nearest application instructions.
- [SEC-05] Do not claim that a change is secure merely because it follows a
  general best practice. Report the controls actually inspected and tested.

## Dependencies and Containers

- [DEP-01] Preserve the existing supported version unless the task requests an
  upgrade or the current version cannot meet a verified requirement.
- [DEP-02] For upgrades, verify compatibility using primary documentation and
  tests, then pin an exact stable version or immutable digest. Do not use
  floating `latest` tags in deployable artifacts.
- [DEP-03] Do not update lockfiles, vendored code, or unrelated dependencies as
  a side effect.

### Docker Helper Scripts

When building an application, always create these four executable scripts next to
its Docker Compose file:

| Script | What it does |
| --- | --- |
| `start.sh` | Check that Docker and the required configuration are available, then build if needed and start every service. |
| `stop.sh` | Stop and remove the application's containers. Keep volumes and data. |
| `restart.sh` | Restart on the current versions and pick up local code and configuration changes. Never upgrade anything. |
| `rebuild.sh` | Update everything the application needs (base images, language runtimes, frameworks, and packages) to the latest LTS version, then rebuild the images and restart. |

- [DOCK-01] `rebuild.sh` uses the newest LTS release, or the newest stable
  release when a project has no LTS line. Never use pre-releases. Write the exact
  versions back to the Dockerfile, Compose file, manifests, and lockfiles, as
  `[DEP-02]` requires.
- [DOCK-02] `rebuild.sh` MUST list each current and new version before changing
  anything, and ask before each major-version jump. Support `--dry-run` (change
  nothing) and `--yes` (no prompts; skip major jumps). Keep databases on their
  current major version unless the user confirms the jump and a data backup
  exists.
- [DOCK-03] `rebuild.sh` MUST back up the files it changes and keep the previous
  images, build and test before replacing running containers, then check service
  health. On failure, restore the previous version and exit nonzero.
- [DOCK-04] All four scripts MUST work from any current directory, be safe to run
  twice, affect only this application, and exit nonzero on failure. They MUST NOT
  delete volumes or persistent data.
- [DOCK-05] `rebuild.sh` is the approved upgrade path, so `[DEP-01]` and
  `[DEP-03]` do not limit what it updates. Creating it is not permission to run
  it: agents run it without `--dry-run` only when the user asks for an upgrade.
- [DOCK-06] Document the four scripts in the application's README. If an existing
  application lacks any of them, report it; add them only when asked.

## Verification

- [TEST-01] After source changes, run the narrowest relevant automated tests,
  syntax checks, linters, or configuration validation available.
- [TEST-02] Use `scripts/agent-verify.sh <changed-file>...` for supported file
  syntax and secret checks. Component-specific tests remain required when they
  exist.
- [TEST-03] Report exact commands and pass, fail, or skip status. Never describe
  a test as passing unless it was executed successfully.
- [TEST-04] If a required check cannot run, explain why, perform the safest
  available fallback, and clearly identify the remaining verification gap.
- [TEST-05] For visible UI changes, inspect the rendered result when a runnable
  environment is available. Capture before/after screenshots only when they
  materially help review.

## Application Versioning

Always increment the application's `x.y.z` version after a medium or large change:

| Size | Examples | Version | From `1.4.2` |
| --- | --- | --- | --- |
| Small | Typo, comment, formatting, or documentation-only edit | No change | `1.4.2` |
| Medium | Bug fix, small feature, behavior or configuration change, dependency update | `z` + 1 | `1.4.3` |
| Large | New feature or page, redesign, database schema change, change across several components | `y` + 1, reset `z` to 0 | `1.5.0` |

- [VER-01] Increment once per completed task, by its largest change, not once per
  file or edit. With multiple agents, only the coordinator does it.
- [VER-02] Change `x` only when the user asks. If a change breaks compatibility,
  treat it as large and recommend a new `x` version to the user.
- [VER-03] Keep the version in one place. Use the application's existing source
  (for example, `VERSION` or `package.json`); if it has none, create a `VERSION`
  file starting at `0.1.0`. Update any other place that must show the same number.
- [VER-04] State the old and new version, and the size chosen, in the completion
  report. When the size is unclear, choose medium.

## Files, Metadata, and Deliverables

- [FILE-01] Production source and configuration stay in their canonical project
  locations. Generated reports, patches, screenshots, diagrams, and fallback
  backups go under `output/<task-slug>/`.
- [FILE-02] Do not add or update timestamps, version numbers, AI attribution, or
  embedded changelogs in every touched file. Update existing metadata only when
  the project format requires it and the value semantically changed. This does
  not apply to the application's own version, which follows `[VER-01]`.
- [FILE-03] Never add comments to formats that do not support them. Do not alter
  binary, generated, vendored, data, or lock files solely for attribution.
- [FILE-04] Create a README only for a reusable, deployable, or operational
  deliverable. A simple patch needs only the final task summary.
- [FILE-05] Use a textual diff summary for code changes. Add a workflow diagram
  only when it clarifies a multi-step architecture, state transition, or test
  procedure.

## Customer-Facing Changes and Documentation

- [DOC-01] When explicitly asked to create public documentation, read and follow
  `.agent/workflows/public-docs.md`.
- [DOC-02] After a completed, verified customer-visible improvement, update
  `changes_customers.md` under the appropriate calendar quarter unless the task
  explicitly excludes release-note changes. Describe the benefit, not internal
  implementation details.
- [DOC-03] Monthly and quarterly summaries are generated only by an explicit
  user request or scheduled automation. Follow
  `.agent/workflows/release-notes.md`; passive repository instructions do not
  initiate calendar-based work.
- [DOC-04] Cite primary sources for external research. Local repository analysis
  should cite relevant file paths and lines when useful.

## Completion Report

Keep the final report concise and include:

- Outcome and files changed
- Old and new application version, when `[VER-01]` applies
- Verification commands and results
- Any remaining risks, skipped checks, or assumptions
- Rollback guidance when required by `[SAFE-05]`


# Autonomous Research

This repository contains RESEARCH.md.

When explicitly launched in research mode:
1. Read RESEARCH.md.
2. Inspect the current repository, recent git history, open issues,
   tests, benchmarks, logs, TODOs, and architecture.
3. Research opportunities to improve:
   - performance
   - security
   - reliability
   - architecture
   - UX
   - cost
   - AI model quality
   - observability
   - testing
4. Prefer evidence-backed improvements over speculative changes.
5. Write findings under research/findings/.
6. Do NOT modify production code unless the research task explicitly
   authorizes an experiment.
7. Never deploy, push, delete data, rotate credentials, or modify
   production systems during autonomous research.
