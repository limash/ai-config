---
name: plan-interview
description: "Interviews the user about a plan, design, decision or idea before any work starts: asks about each open decision in rounds, with a recommended answer, until both sides agree. Use when the user asks to be interviewed, questioned or grilled, wants a plan or idea challenged or stress-tested, or says to ask questions before starting. Not for a task that is already clear, where one or two ordinary questions are enough."
---

# Plan Interview

Interview the user until you both understand the plan in the same way. Do not start the work before the user confirms the result.

**Main rule:** facts are your job, decisions are the user's. Look up everything that the files, tools or documentation can tell you. Ask the user only what they alone can decide.

## Prepare

1. Read the material that the plan touches.
2. List the open decisions, and note which ones depend on others. If another loaded skill lists decisions for this kind of work, include them.
3. Separate the small decisions: those that are cheap to change later. Do not ask about them. Choose an answer and show it in the final summary.

## Ask in rounds

A round holds every open decision that does not depend on another open decision. Put the decision with the largest effect first. Then wait for the answers.

Example: "Which database?" and "Who are the users?" can be in one round. "Which table layout?" depends on the database, so it goes in a later round.

Write each question like this:

```
**1. <The question, so that "yes" accepts the recommendation>**
<What depends on it, and the other options, in one to three sentences.>
*Recommended:* <answer, and the reason>
```

- **Number the questions** through the whole interview, so that the user can answer "1 yes, 2 no, 3 the second option".
- **Make each question concrete.** Name the real file, part or number. "Must `load_config` still read the old files?" is better than "What about compatibility?"
- **Challenge the plan.** If it has a weak point, a contradiction or a simpler alternative, ask about it. Ask also if the work is needed at all.
- **Do not guess a missing answer.** If the user skips a question, ask it again in the next round.

After each round, update the list. An answer can remove questions, add new ones or change an earlier decision. If two answers conflict, say so and ask which one is right.

## Finish

The interview ends when no decision is open, or when the user wants to stop. If the user stops early, use your recommended answers for the rest.

Write a short summary:

- the decisions
- the answers that you chose yourself, marked as such
- what remains unknown, and how to find it out

Ask the user to confirm the summary. Start the work only after that, and only if the user asked for the work and not just for the interview.
