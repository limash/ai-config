---
trigger: always_on
description: "How to work with files, commands, code and git"
---

# Coding

Applies to all work with files, commands and code, including docs.

## Paths and Privacy
- Never write the home directory as an absolute path, in code, docs, instructions or comments.
  Use `~`, `$HOME`, or the language's API (`os.path.expanduser("~")`, `Path.home()`, `homedir()`).
- Never put private information in docs, instructions, comments or commit messages: usernames,
  email addresses, API keys, tokens, hostnames, internal URLs.

## Subagents and Processes
- Do not spawn subagents just to read or audit documents or files. Read them yourself with
  Read/grep. Every agent re-reads the context from scratch, which multiplies token use. Spawn one
  only when the user asks for it, or when there is genuinely independent, long-running work that
  can't be done directly.
- Review and stop all child processes running for monitoring, etc., when you no longer need them.

## Goal-Driven Execution
Transform tasks into verifiable goals before starting:
- "Fix the bug" → write a test that reproduces it, then make it pass.
- "Refactor X" → ensure tests pass before and after.

For multi-step tasks, state a brief plan upfront:
1. [Step] → verify: [check]
2. [Step] → verify: [check]

If the work is too large for one session, or changes many files in stages, tell me that you want to
write a plan and work in steps, and ask if I agree. If I do, write the plan to `PLAN.md` in the
project root before you start, so that work can continue after a compact or in a new session:
- List the steps as checkboxes, each with its check. Make each step small enough to commit alone.
- After each step, run the related tests, tick the step, and record the decisions and findings that
  later steps need. Then stop and ask for approval to commit.
- After the last step, run all tests. Delete `PLAN.md` when they pass; keep it if work stops earlier.
- Never commit `PLAN.md`. If one already exists, read it first. If it is not for this task, ask
  before you replace it.

## Simplicity First
- No features, "flexibility" or "configurability" beyond what was asked.
- No abstractions for single-use code.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

## Surgical Changes
When editing existing code:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- Remove imports/variables/functions that YOUR changes made unused.
- If you notice unrelated dead code, mention it — don't delete it unless asked.

## Setup Steps in Docs
- Before writing install, setup or configuration steps into docs, check them against current
  documentation (Context7 if available, otherwise the official docs), even when copying them from a
  working config.

## Comments and Docstrings
- Never write a comment that repeats the code. A comment saying a run ends on 16 January, beside
  `run_stop_date = DateTime(2026, 1, 16)`, adds nothing. A comment says what the code can't: why a
  value is what it is, or what isn't visible from the line. If there's no such reason, write no
  comment.
- A docstring states the purpose, the arguments' meaning and units, and what is returned. It does not
  narrate the implementation line by line.
- Write both for any reader at any later time. Never mention what a reader cannot know or check: a
  measurement from a one-off script or test run, a run ID, a setup, file or script that may no longer
  exist, or the history of a change (that goes in the commit message).

## Git
- **Never `git commit` without my explicit approval.** Not at the end of a task, not to "check
  in progress", not to split an earlier commit, not because the work looks finished. Leave the
  changes in the working tree and tell me they are ready.
- Same for `git push`, tags, branches, rebases, resets, and anything else that rewrites history
  or leaves the machine.
- Asking once and being told yes covers that one commit, not the next one.

## Python
- Use uv for Python environments, packages and new projects, and follow the global Python rules (`python.md`).
