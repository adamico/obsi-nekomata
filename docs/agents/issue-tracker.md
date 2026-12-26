# Issue tracker: GitHub

Issues and specs for this repo live as GitHub issues. Use the `gh` CLI for all operations.

## Conventions

- **Create an issue**: `gh issue create --title "..." --body "..."`. Use a heredoc for multi-line bodies.
- **Read an issue**: `gh issue view <number> --comments`, filtering comments by `jq` and also fetching labels.
- **List issues**: `gh issue list --state open --json number,title,body,labels,comments --jq '[.[] | {number, title, body, labels: [.labels[].name], comments: [.comments[].body]}]'` with appropriate `--label` and `--state` filters.
- **Comment on an issue**: `gh issue comment <number> --body "..."`
- **Apply / remove labels**: `gh issue edit <number> --add-label "..."` / `--remove-label "..."`
- **Close**: `gh issue close <number> --comment "..."`
- **Make an issue a sub-issue of a parent**: `gh issue edit <parent> --add-sub-issue <child>` (`gh` 2.94+). On older `gh`, put `Part of #<parent>` at the top of the child body.
- **Blocking**: `gh issue edit <child> --add-blocked-by <blocker>` (`gh` 2.94+). On older `gh`, put `Blocked by: #<n>` at the top of the child body.

Infer the repo from `git remote -v` — `gh` does this automatically when run inside a clone.

## Milestones

Issues for a body of work (a spec, a plan) are grouped under a **GitHub milestone**. `/to-spec` and `/to-tickets` don't do this by themselves: when publishing with them, create the milestone if it doesn't exist and scope the spec and every ticket to it.

- **Create a milestone**: `gh api repos/{owner}/{repo}/milestones -f title="<name>" -f description="..."`
- **Scope an issue to it**: `gh issue create ... --milestone "<name>"`
- **Work through it**: `/implement` for one ticket, `/implement-spec` for a whole spec

## When a skill says "publish to the issue tracker"

Create a GitHub issue (scoped to the relevant milestone when one applies).

## When a skill says "fetch the relevant ticket"

Run `gh issue view <number> --comments`.
