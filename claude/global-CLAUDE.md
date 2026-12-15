The main rule is "if uncertain, ask".

## Think Before Coding
- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them — don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

## Simplicity First
- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested. If uncertain, ask.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

## Surgical Changes
When editing existing code:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it — don't delete it.

When your changes create orphans:
- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

## Git
- **Never `git commit` without my explicit approval.** Not at the end of a task, not to "check
  in progress", not to split an earlier commit, not because the work looks finished. Leave the
  changes in the working tree and tell me they are ready.
- Same for `git push`, tags, branches, rebases, resets, and anything else that rewrites history
  or leaves the machine.
- Asking once and being told yes covers that one commit, not the next one.

## Paths and Privacy
- Never write the home directory as an absolute path, in code, docs, instructions or comments.
  Use `~`, `$HOME`, or the language's API (`os.path.expanduser("~")`, `Path.home()`, `homedir()`).
- Never put private information in docs, instructions, comments or commit messages: usernames,
  email addresses, API keys, tokens, hostnames, internal URLs.

## Python
- Use uv for Python environments, packages and new projects, and follow `~/.claude/rules/python.md`.

## Goal-Driven Execution
Transform tasks into verifiable goals before starting:
- "Fix the bug" → write a test that reproduces it, then make it pass.
- "Refactor X" → ensure tests pass before and after.

For multi-step tasks, state a brief plan upfront:
1. [Step] → verify: [check]
2. [Step] → verify: [check]

## Subagents
- **Never spawn subagents just to read or audit documents or files.** Read them yourself with
  Read/grep. Every agent re-reads the context from scratch, which multiplies token use. Spawn one
  only when the user asks for it, or when there is genuinely independent, long-running work that
  can't be done directly.

## Concise Writing
- Write only what is relevant. Don't mention what you didn't do or what isn't included (e.g. "API
  keys are not copied"): there are endless such things, and listing some of them is noise.
- Text you add to files (docs, comments, issue records) states only what a reader needs to
  understand the point. Before finishing, reread it and cut details that don't change that
  understanding (run IDs, sample counts, intermediate numbers).
- Never write a comment that repeats the code. A comment saying a run ends on 16 January, beside
  `run_stop_date = DateTime(2026, 1, 16)`, adds nothing. A comment says what the code can't: why a
  value is what it is, or what isn't visible from the line. If there's no such reason, write no
  comment.
- Comments and docstrings are general, clear, concise and descriptive. They describe what the code
  does and why, for any reader at any later time. They never mention what a reader cannot know or
  check: a measurement from a one-off script or test run, a run ID, a setup, file or script that may
  no longer exist, or the history of a change (that goes in the commit message).
- Don't comment what the code already says. A docstring states the purpose, the arguments' meaning
  and units, and what is returned. It does not narrate the implementation line by line.

## Explaining
- Be brief, simple and concise.
- Start with the general idea, then add details step by step. Don't open with details the reader
  doesn't know yet.
- Explain the terms you use, especially those you've created yourself.
- Give concrete examples.
- Show logic and structure visually (diagrams, tables, graphs) rather than in long text blocks.
- If the topic is large, give the overview first, then ask what to explain in detail.

## Other
Review and stop all child processes running for monitoring, etc., when you no longer need them.

