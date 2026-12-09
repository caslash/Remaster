---
name: start
description: Start work on a Jira story. Creates the feature/rmstr-N branch off dev, reads the ticket (description, acceptance criteria, comments), lays out what each acceptance criterion needs in the code, then reviews the owner's changes one criterion at a time until every one is met.
argument-hint: <ticket number, e.g. 18 or RMSTR-18>
disable-model-invocation: true
allowed-tools: Bash(git status:*), Bash(git fetch:*), Bash(git switch:*), Bash(git branch:*), Bash(git rev-parse:*), Bash(git rev-list:*), Bash(git pull --ff-only:*), Bash(git diff:*), Bash(git log:*), Bash(git ls-remote:*), mcp__atlassian-mcp-server__getJiraIssue, mcp__atlassian-mcp-server__getAccessibleAtlassianResources
---

# /start: work through a story's acceptance criteria

Ticket argument: `$ARGUMENTS`

The owner writes all of the app's code. This skill does not change that: everything below is prose and pointers (`file:line`, type and API names, documentation links), never code, snippets or diffs. See the ground rule in `AGENTS.md`. The usual exception for tests and test support (mocks, simulated services, seeders, sample data) applies, but write them only when the owner asks.

There are three phases: set up the branch, brief the story, then review loop. Run phases 1 and 2 straight through, then stop and wait for the owner.

## Phase 1: the branch

1. **Work out the key.** Accept `18`, `rmstr-18` or `RMSTR-18`. The Jira key is `RMSTR-<n>` and the branch is `feature/rmstr-<n>` (lowercase). If no number was given, ask for one and stop.
2. **Check the working tree** with `git status --porcelain`. If there are uncommitted changes, stop and ask what to do with them (commit them on their branch, stash them, or bring them along). Don't stash or discard anything without asking.
3. **If `feature/rmstr-<n>` already exists** (locally, or on `origin` per `git ls-remote --heads origin`), switch to it rather than creating it. Say that you're resuming, and treat its commits as work already done when you brief the story.
4. **Otherwise, branch off an up-to-date `dev`:**
   - `git fetch origin dev`.
   - If local `dev` has commits that aren't on `origin/dev`, stop and tell the owner. Story work never sits on `dev`, so those commits probably belong on a feature branch.
   - Switch to `dev`, fast-forward it to `origin/dev` with `git pull --ff-only`, then create and switch to `feature/rmstr-<n>`.
   - Don't push the branch. The owner pushes when they're ready.
5. Report the branch in one line, and say whether it's new or resumed.

## Phase 2: brief the story

### Read the ticket

Use `mcp__atlassian-mcp-server__getJiraIssue`, with cloudId `calexslash.atlassian.net`. If that's rejected, look the ID up with `getAccessibleAtlassianResources`. Pass `responseContentFormat: "markdown"`. Request these fields: `summary`, `description`, `status`, `issuetype`, `parent`, `labels`, `issuelinks`, `comment`, `attachment`.

- **If the issue isn't found,** say so and stop. Don't guess at the story from its number.
- **If `comment.total` is more than the comments returned,** say so. Don't summarise a partial thread as complete.

### Know how these tickets are written

- **The description** has a **Story** line ("As a collector…"), a **Map location** line (activity › step · release · client/server), **Notes / dependencies**, and an **Acceptance criteria** list of Given / When / Then bullets. It may also have a **Design** section linking artboards on the design canvas (a claude.ai artifact).
- **The comments often amend the story.** Refinement comments ("Refinement YYYY-MM-DD: …", "Decided YYYY-MM-DD: …") reword or replace criteria, drop or add scope, and point to newer design artboards. Descriptions often aren't edited, because an automated edit would drop the embedded design images. So read every comment in date order, and the latest word wins. A comment that says "the app wins" over the description means the built behaviour is the spec.
- **Implementation summary comments** ("Implementation summary YYYY-MM-DD: what was built") mean the work was at least partly done before. Check them against the code.

### Build the effective acceptance criteria

Start from the description's list. Apply each amending comment, and record where each criterion came from (description, or a comment by its date). Number the criteria AC1, AC2 and so on. Keep each in Given / When / Then form, reworded only where a comment changed it.

### Map each criterion to the code

Use the repo layout in `AGENTS.md` to find where each criterion lands, then read those files. Don't rely on memory or on the layout alone. Spawn an `Explore` agent only if a criterion touches many areas you can't place.

For each criterion, work out:

- **Already there:** what in the code already satisfies it, partly or fully, with `file:line`.
- **What's needed:** the changes in prose, as file by file steps. For each step, give the file, then the type, view or modifier involved, with the Apple or NestJS API to reach for and a documentation link where it helps. Name new files and their folder (`Pages/`, `Components/`, `ViewModels/`, `Services/` with a protocol in `Services/Interfaces/`, and so on). Follow the iOS conventions in `AGENTS.md`: Observation, FactoryKit injection, MainActor default, PopupView for banners.
- **Where it can be checked:** the `Remaster_Sim` scheme (and which sample barcode or query reaches it), unit tests, UI tests on iPhone 18 Pro and iPhone Duo, or a device only (live camera, haptics, torch).
- **Backend and contracts:** if it touches the backend, cover the endpoint contract in `backend/docs/`, and whether the sample editions in `ios/Mocks/Editions.bundle` need to follow it.

If a design artboard is linked and a criterion depends on layout or copy, read the artboard with the claude-artifacts `read_artifact` tool, and use the canvas's wording and structure.

### Respond with this outline

1. **RMSTR-<n>: <summary>.** Then the status, the epic (parent), the labels, the branch (new or resumed), and the Jira link.
2. **Story:** the "As a collector…" line and its map location.
3. **Acceptance criteria:** one block per criterion, in this format:
   - **AC<k>: <short name>**. Its source, if a comment changed or added it.
   - The Given / When / Then text.
   - **Already there:** … (or "nothing yet")
   - **What's needed:** the steps described above.
   - **Check it by:** …
4. **Raised in the comments:** decisions, scope changes, design pointers, deferred items and open questions from the comment thread, each with its date. Call out anything that conflicts with the description or with `AGENTS.md`, and any criterion that rests on a **Proposed** decision in `AGENTS.md`.
5. **Watch out for:**
   - Linked issues that block this one and aren't Done.
   - Privacy: anything sent off the device needs a criterion saying no library contents or identifiers are sent and nothing is logged (`AGENTS.md` §2).
   - Docs this story will make stale: the `AGENTS.md` layout, `backend/docs/`.
   - Anything only checkable on a device.
6. **Suggested order:** usually the criteria's own order, unless one builds on another. Then the progress checklist (below), and end with: "Start with AC1 and tell me when it's ready for review."

Keep the language plain. Don't pad.

## Phase 3: the review loop

The owner works through the criteria and says when one is ready ("ready", "check AC2", "review", and so on). On each request:

1. **Gather the change.**
   - Uncommitted work: `git diff` and `git diff --staged`. Criteria already met are committed (step 5), so this is usually the work on the current one.
   - Committed work on the branch: `git diff dev...HEAD`, for context and for the owner's own commits.
   - New files: `git status --porcelain`. Read untracked files directly.
   - Read the touched files in full where the diff alone doesn't show the behaviour.
2. **Judge the current criterion clause by clause.** For each of Given, When and Then, decide whether the code makes it true and point to the `file:line` that does. Trace the path a user would take: entry point, state change, what's shown. Cover:
   - the edge cases the clause implies (empty, failure, cancel, going back, iPhone Duo layouts);
   - accessibility identifiers the UI tests will need;
   - the conventions in `AGENTS.md`.
3. **Build** when the change touches Swift: the `build` command's approach. Run the relevant tests when they exist. Report failures faithfully. If a failure comes from the app code, explain it; don't fix it.
4. **Give a verdict.**
   - **Met:** say so plainly, with the `file:line` evidence for each clause. Mark it done in the checklist, then present the next criterion. Re-check its "already there" and "what's needed" against the code as it now stands, since the work on earlier criteria may have changed them.
   - **Not yet:** list each gap: which clause, `file:line`, what's wrong or missing, why it matters, and the direction to fix it. Prose only. Then wait for the next round.
5. **Commit a criterion once it's met**, before presenting the next one, on `feature/rmstr-<n>`.
   - Commit only that criterion's changes. Stage its files by path. When a file also holds work for another criterion, stage just this criterion's hunks with a patch through `git apply --cached`, never `git add -p`. Leave everything else unstaged: agent config, docs, and work on later criteria.
   - If its changes can't be cleanly separated from other work, say so and ask the owner whether to commit them together or wait.
   - Message: `[RMSTR-<n>] <what the criterion delivers>`, then a short body saying what changed for the user, plus any amendment agreed during review, then the attribution lines the session asks for.
   - Don't push, amend or rebase. Report the commit hash in the verdict. A build or test failure that comes from tests, not the criterion, doesn't block the commit; mention it.
   - A criterion that was already met before the story started, or one that's skipped or moved, has nothing to commit.
6. **Report other problems separately** under "Also noticed": bugs, convention slips, and problems that will bite a later criterion. Don't let them block the current verdict unless they break it.
7. **Follow the owner's lead.** If they built several criteria at once, review each one. If they ask to skip a criterion, mark it skipped, not done. If they change scope mid-story, record it as an amendment to the criteria.

At the end of every reply in this phase, show the progress checklist, so it survives a long session:

```
RMSTR-<n> · feature/rmstr-<n>
[x] AC1 <short name>
[>] AC2 <short name>  (in progress)
[ ] AC3 <short name>
[-] AC4 <short name>  (skipped)
```

## When every criterion is met

1. **Recap** what each criterion now rests on (`file:line`), and anything checked only on a device.
2. **Offer the wrap-up steps** below, and don't do any of them unasked:
   - **Tests:** write or extend unit and UI tests (agents may write tests). Run the full suite on iPhone 18 Pro and iPhone Duo.
   - **Docs:** update the `AGENTS.md` layout and conventions, and `backend/docs/`, where this story changed them.
   - **Jira:** draft an implementation summary comment in the usual "Implementation summary YYYY-MM-DD: what was built" form. Show it to the owner first, and post it only once they approve. Don't transition the issue unless asked.
   - **Commit and PR:** each criterion is already committed. Commit the wrap-up work (tests, docs) on `feature/rmstr-<n>`, and open a PR into `dev`, when the owner asks.
