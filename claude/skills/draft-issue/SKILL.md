---
name: draft-issue
description: "Turns rough notes, a bug or an idea into a GitHub issue that a teammate or a Claude session can work on without more questions, and creates it after the user approves the text. Use when the user asks to draft, write, open or file an issue, or to split work into issues. Not for resolving an existing issue or only reading one."
argument-hint: "[notes]"
---

# Draft Issue

**Main rule:** GitHub has no draft state for repository issues, and creating one notifies people. Show the text in the chat and create the issue only after the user approves it.

## Prepare

1. Find the target repository: `gh repo view --json nameWithOwner,parent,hasIssuesEnabled,visibility`. If it is a fork, ask whether the issue belongs in the fork or in its parent.
2. Search for duplicates, open and closed: `gh issue list --state all --search "<words>"`. If one matches, show it and ask before you continue.
3. Read `CONTRIBUTING` and `.github/ISSUE_TEMPLATE/`, if they exist.
4. Check the notes against the code. If a bug is cheap to reproduce, reproduce it. Mark what you did not confirm as unconfirmed.

## Write

Use the repository's own template if it has one. For a YAML form, use its field labels as headings. Otherwise use this one, and leave out the sections that would be empty:

```markdown
## Problem
<What happens now and whom it affects. For a bug: the steps to reproduce it, the error and the version.>

## Desired behavior
<What happens after the work is done, including edge cases.>

## Acceptance criteria
- [ ] <A result that one command or one look can check>

## Out of scope
- <Related work that this issue does not include>

## Blocked by
- <#12, or owner/repo#12 for another repository>
```

- **Title:** name the result or the symptom. "Simulation stops when the forcing file has a time gap" is better than "Fix forcing".
- **Describe behavior, not steps.** The person who does the work chooses how.
- **Name functions, types and options, not file paths or line numbers.** Those are often out of date when the work starts.
- **Make each criterion testable.** "A run over a two-hour gap finishes and logs one warning" is better than "gaps work correctly".
- **Remove private details** from logs and examples: home directories, usernames, hostnames, tokens, internal URLs.

## Split

Make one issue for each result that can be merged and checked alone. Do not split by layer, such as one issue for code and one for its tests. If there are several issues, first show a numbered list with the title of each and what blocks it. If the work covers several repositories, make at least one issue in each.

## Approve and create

Show the repository, title, full text and any labels. Use only labels that exist (`gh label list`). Ask for approval, and in the same question ask if the issue must be assigned to the user.

After approval, write the text to a temporary file outside the repository and run `gh issue create --repo <owner/repo> --title "<title>" --body-file <file>`, with `--label` and `--assignee @me` if approved. Create blocking issues first, so that the others can use their numbers. Give the user the links.
