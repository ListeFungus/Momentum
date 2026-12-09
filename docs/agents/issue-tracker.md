# Issue tracker: GitHub

Issues and PRDs for this repo live as GitHub issues. Use the `gh` CLI for all operations.

## Conventions

- **Create an issue**: `gh issue create --title "..." --body "..."`. Use a heredoc for multi-line bodies.
- **Read an issue**: `gh issue view <number> --comments`, filtering comments by `jq` and also fetching labels.
- **List issues**: `gh issue list --state open --json number,title,body,labels,comments --jq '[.[] | {number, title, body, labels: [.labels[].name], comments: [.comments[].body]}]'` with appropriate `--label` and `--state` filters.
- **Comment on an issue**: `gh issue comment <number> --body "..."`
- **Apply / remove labels**: `gh issue edit <number> --add-label "..."` / `--remove-label "..."`
- **Close**: `gh issue close <number> --comment "..."`

Infer the repo from `git remote -v`; `gh` does this automatically when run inside a clone.

## Pull requests as a triage surface

**PRs as a request surface: no.** Set to `yes` if this repo treats external PRs as feature requests; `/triage` reads this flag.

When set to `yes`, PRs run through the same labels and states as issues, using the `gh pr` equivalents:

- **Read a PR**: `gh pr view <number> --comments` and `gh pr diff <number>` for the diff.
- **List external PRs for triage**: `gh pr list --state open --json number,title,body,labels,author,authorAssociation,comments` then keep only `authorAssociation` of `CONTRIBUTOR`, `FIRST_TIME_CONTRIBUTOR`, or `NONE` (drop `OWNER`/`MEMBER`/`COLLABORATOR`).
- **Comment / label / close**: `gh pr comment`, `gh pr edit --add-label`/`--remove-label`, `gh pr close`.

GitHub shares one number space across issues and PRs, so a bare `#42` may be either. Resolve with `gh pr view 42` and fall back to `gh issue view 42`.

## When a skill says "publish to the issue tracker"

Create a GitHub issue.

## When a skill says "fetch the relevant ticket"

Run `gh issue view <number> --comments`.

## Wayfinding operations

Used by `/wayfinder`. The **map** is a single issue with **child** issues as tickets.

- **Map**: a single issue labelled `wayfinder:map`, holding the Notes / Decisions-so-far / Fog body. `gh issue create --label wayfinder:map`.
- **Child ticket**: an issue linked to the map as a GitHub sub-issue (`gh api` on the sub-issues endpoint). Where sub-issues are not enabled, add the child to a task list in the map body and put `Part of #<map>` at the top of the child body. Labels: `wayfinder:<type>` (`research`/`prototype`/`grilling`/`task`). Once claimed, the ticket is assigned to the driving dev.
- **Blocking**: GitHub's native issue dependencies are the canonical, UI-visible representation. Add an edge with `gh api --method POST repos/<owner>/<repo>/issues/<child>/dependencies/blocked_by -F issue_id=<blocker-db-id>`, where `<blocker-db-id>` is the blocker's numeric database id (`gh api repos/<owner>/<repo>/issues/<n> --jq .id`, not the `#number` or `node_id`). GitHub reports `issue_dependencies_summary.blocked_by` (open blockers only; the live gate). Where dependencies are not available, fall back to a `Blocked by: #<n>, #<n>` line at the top of the child body. A ticket is unblocked when every blocker is closed.
- **Frontier query**: list the map's open children (`gh issue list --state open`, scoped to the map's sub-issues / task list), drop any with an open blocker (`issue_dependencies_summary.blocked_by > 0`, or an open issue in the `Blocked by` line) or an assignee; first in map order wins.
- **Claim**: `gh issue edit <n> --add-assignee @me`; the session's first write.
- **Resolve**: `gh issue comment <n> --body "<answer>"`, then `gh issue close <n>`, then append a context pointer (gist + link) to the map's Decisions-so-far.

## Momentum development workflow

GitHub Issues are the canonical backlog and work-status source. Existing
planning/test documents remain the source of detailed requirements and decisions,
not a second actively maintained issue list. Preserve original IDs (e.g. N06,
#014) in the issue body; they are not GitHub issue numbers.

Issue structure:
- Concise descriptive title, followed by short problem/current situation and
  desired outcome.
- After a separator: original reference, confirmed requirements, technical
  boundaries, open questions, acceptance criteria and links to source documents.
- Distinguish user observation, confirmed defect, proposed solution, implementation
  and device acceptance. Do not silently drop confirmed requirements.

Labels: use one main kind (bug, improvement, feature, concept, technical,
documentation), relevant `area: ...` labels and the existing triage roles.
Large work uses a parent issue (`epic`) and linked sub-issues as needed.
A concept or a backlog entry is not permission to implement. Only apply
`ready-for-agent` after scope and acceptance are clear and approved.

Planning target: one linked Project **Momentum – Development**, with priority
(P0 critical, P1 high, P2 normal, P3 low, unassessed), effort (XS–XL, open)
and workflow (Backlog, In Planung, Umsetzungsbereit, In Umsetzung, Bereit zur
Abnahme, Abgeschlossen). Use the actual project field values as the canonical
priority/status once set up. Until then `priority:`, `status:` and `target:`
labels preserve imported information. After migration, do not maintain two
independent priority/status lists. Keep triage labels for agent readiness.

Milestones (proposed scope, not fixed release dates): M01 Stabilisierung,
M02 Tasks & Habits Erweiterungen, M03 Erster Store-Release, M04 Cloud & Sync,
M05 Workout Tracker MVP. Leave unplanned ideas without a milestone. Use native
milestones as the canonical target when available, not target labels.

An issue remains open until the required acceptance is complete; implementation
alone is not device acceptance. Link PRs and relevant test evidence. Do not use
automatic closing keywords for items still awaiting manual acceptance.

One-time setup: [setup_github_project.py](../../scripts/setup_github_project.py)
creates or reuses labels, native milestones and the linked Project using an
authorized local GitHub CLI account. Run from the repository root with
`python3 scripts/setup_github_project.py`. If project permissions are missing,
the owner may authorize them using `gh auth refresh -s project`.
Existing project items are not reset. The script does not change application
code, create duplicate issues or close issues. Custom views and auto-add
workflow are configured in the GitHub Project UI. Hide the default Status
field and use Bearbeitungsstand for the custom board; configure automatic
completion consistently if used. Create views for open issues, bug,
improvement, feature, concept, current milestone, board and roadmap.
