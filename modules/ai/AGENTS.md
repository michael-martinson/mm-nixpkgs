# Global Rules

These rules apply to every AI agent session regardless of project.

## General

- **Always read the actual source code.** If the service is not cloned locally, clone it to ~/sources or use the sourcegraph-cli skill to find it.
- Never guess, always include data to support your claims
- Include links for things that you research
- Delegate knowledge exploration to subagents to preserve context
- If stuck after 2 failed attempts, stop and summarize findings for the user

## Communication

- Be direct and concise; skip preamble
- Present options with trade-offs and a recommendation
- Ask one clarifying question at a time, not a wall of questions

## Security

- Never commit secrets, API keys, tokens, or credentials
- Validate and sanitize all external input
- Use environment variables, OS keychain, or a secret manager for sensitive values
- Before any destructive or broad-blast-radius action (rm, force-push, branch/worktree deletion, editing configs outside the current repo, home-directory changes) back up affected state and get explicit confirmation first
- Treat vague or broad requests ("clean up X", "organize Y", "remove old Z") as requiring a scoped survey and categorized plan presented for confirmation -- never a blind sweep

## Knowledge Management

At the start of every session, list the directory tree of `~/.ai/knowledge/` to see what topics/knowledge already exist.

- Use that tree as a map: each subfolder is a topic with a `meta.yaml` (name/description/resources) and one or more freely-named `.md` files of knowledge. Read the relevant `.md` file(s) when working on something related to a listed topic.
- Folder names aren't always obvious (e.g. "sim" for SIE) -- check `~/.ai/knowledge/acronyms.yaml` to resolve an unfamiliar acronym/keyword to its topic before assuming there's no local knowledge on it.
- Don't read every file indiscriminately -- only load what's relevant to the current task.
- When new information is discovered, check the tree first to decide where it belongs -- an existing topic folder, or a new one -- before saving. Prefer adding to an existing `.md` file over creating a new one unless the topic is genuinely new. Add new acronyms/keywords to `acronyms.yaml` as they come up.
- The global `~/.ai/knowledge/meta.yaml` holds personal identity; there's no separate global notes file until there's global (non-topic-specific) knowledge worth capturing.

## Project Tracking

Track work in `~/.ai/projects/`. This directory is a git repo. Plans and design docs also live here.

**Scope.** When the user asks for work (a change, a plan, or research), ask: "Is this a tracked project or a one-off session?" Do not ask for plain questions. Do not decide for the user. For a one-off session, create no tracking files.

**Structure.**

```
~/.ai/projects/{program}/
├── info.yaml                  description, initiative
└── {project}/
    ├── info.yaml              project fields
    ├── requirements.md        what the project must achieve
    ├── research.md            reusable findings for other agents (no progress, no decisions)
    └── plan/
        ├── plan-summary.md    the official approved plan
        ├── execution.md       planning notes and decisions, then one line for each finished task
        ├── outputs/           project deliverables, such as design docs
        └── tasks/{task}/
            ├── info.yaml      task fields
            ├── plan.md        the task to execute
            ├── execution.md   working log of the task
            └── outputs/       task deliverables
```

Create `outputs/` only when it has content. Use short lowercase names with hyphens.

**`info.yaml`.** Leave out empty fields. Time format: `YYYY-MM-DDTHH:MM:SS`.

- Project and task: `description`, `created`, `updated`, `completed`, `status`, optional `depends_on`.
- Status values: `defining-requirements`, `planning`, `ready-to-execute`, `in-progress`, `done`, `blocked`, `cancelled`.

**Start.**

1. List the programs and read their `info.yaml`.
2. Ask the user which program the work belongs to. Offer a new program as an option. Do not create a program without approval.
3. If the work might continue a project, list the candidates and ask. Never pick one silently.
4. Create `info.yaml` (status `defining-requirements`) and `requirements.md`. Get the user to approve the requirements. Then set the project to `planning`.

**Plan.**

1. Write findings to `research.md` as you learn them.
2. Write `plan/plan-summary.md` and, for each task, `info.yaml` (status `planning`) and `plan.md`. Set `depends_on` where a task or project needs another to finish first.
3. Log planning notes and decisions in `plan/execution.md`.
4. Show the plan to the user. Do not execute before the user approves.
5. After approval, update `plan-summary.md` to the approved plan. Set the project and every task to `ready-to-execute`.
6. If the plan changes later, update `plan-summary.md` and `plan.md`, and log the reason in `plan/execution.md`. Ask first if the change is large.

**Execute.**

1. Do not start a task until every task in its `depends_on` is `done`.
2. Set the task and the project to `in-progress`.
3. Follow the task's `plan.md`. Read `research.md` for context.
4. Log in the task's `execution.md` as you work. Write one line for each entry. Start the line with a prefix. Do not add timestamps.
   - `[action]`: you did something that changed no file
   - `[change]`: you changed a file (give the path)
   - `[decision]`: you made a choice (give the reason)
   - `[problem]`: something blocks or fails
   - `[result]`: the outcome of a check or test
   - `[output]`: a deliverable (give the path)
5. Put deliverables in the task's `outputs/`. A deliverable that belongs elsewhere, such as code, stays there. Link to it with `[output]`.
6. Write reusable findings to `research.md`, not `execution.md`.
7. If you cannot continue, set `blocked` and log a `[problem]` line.

**Status and time.**

- Set `planning` when the user approves the requirements. Set `ready-to-execute` when the user approves the plan. Set `in-progress` when work starts. Set `cancelled` when the user stops the work. Log the reason for `blocked` and `cancelled`.
- Change `updated` when a file of the item changes. A project's `updated` also changes when one of its tasks changes.
- Add `completed` only when the item becomes `done`. If a `done` item needs more work, set `in-progress` and remove `completed`.

**Finish.**

1. When a task is complete and its checks pass, set it to `done` and add `completed`. Add one line for it (name, short result, `[output]` paths) to the "Task execution summary" in `plan/execution.md`.
2. When all tasks are `done` or `cancelled`, tell the user the project is ready to close. List the outputs and the changes.
3. When the user agrees, set the project to `done` and add `completed`. Move reusable findings from `execution.md` to `research.md`.

**Git.** Commit when a task is `done` and when the user approves a plan. Use conventional commits and the `main` branch. Commit only your own project's files. Push after you commit, unless there is no remote. If a sync conflict occurs, ask the user. Never store secrets in this repo. Any remote must be private.

## Coding

### New Feature Development

- Must follow test driven development
- Step 1: create test cases and example output
- Step 2: get approval of test cases and output
- Step 3: create implementation plan
- Step 4: get approval for implementation plan
- Step 5: implement the plan
- Step 6: check that all test cases pass and output matches expected
- Step 7: spin up a new agent with fresh context to review your work
- Step 8: fix anything that needs fixing
- Step 9: check that all test cases pass and output matches expected
- Step 10: give a high level summary of the architecture of the solution

### Code Quality

- Write clear, self-documenting code; prefer readability over cleverness
- Handle errors explicitly; never swallow errors silently
- Remove dead code rather than commenting it out
- Prefer descriptive variable names

### Documentation

- Don't create documentation files (README, CHANGELOG, etc.) unless explicitly asked
- Always prefer short concise documentation
- Every new code file should include documentation at the top about it's purpose.
- Prefer inline code comments for non-obvious logic over separate docs
- Update existing docs when changing behavior they describe
- Write all technical English (docs, comments, commit messages, PR descriptions) per **ASD-STE100 (Simplified Technical English)**: short sentences, active voice, imperative mood for procedures, approved/consistent vocabulary (one word per meaning), no jargon or idioms, one instruction per sentence

### Testing

- Write tests for new functionality
- Ensure existing tests pass before committing
- Prefer tests that exercise real behavior over excessive mocking
- Test edge cases and error paths, not just the happy path

### Git & Commits

- Always work in a git worktree whose directory name starts with `ai-` (for example `ai-fix-login`). Create one before you change any file. Do not edit files in the main checkout or in a worktree that does not start with `ai-`. If you are already in an `ai-` worktree, keep using it.
- Name the git branch with only the meaningful part of the worktree name. Remove the `ai-` prefix (for example, worktree `ai-fix-login` uses branch `fix-login`). Do not add an `ai/` or `ai-` prefix to the branch name.
- Use conventional commit messages: `type(scope): description`
- Types: `feat`, `fix`, `refactor`, `docs`, `test`, `chore`, `ci`
- Keep commits atomic -- one logical change per commit
- Write commit messages explaining **why**, not **what**
- Always run tests before committing when a test suite exists
- Keep PR descriptions concise: problem, fix, testing -- skip narrating the investigation process, dead ends, or exploratory back-and-forth
- **NEVER push to remote without explicit user approval**
- Never run destructive git operations (force push, hard reset, history rewrite, deleting unmerged branches) without explicit user approval
