---
name: diagnosing-model-bugs
description: "Checklist for hard bugs in numerical models, simulations, training pipelines and data preparation. Use when the cause is not clear from the error message or a first fix failed: NaN or blow-up, drift or lost conservation, CPU and GPU results that differ, training that diverges or does not learn, wrong values in prepared data, unexplained slowdown. Also use when the user asks to diagnose a model, a training run or prepared data. Not for errors that name their own cause, such as a typo, a missing import or a wrong path."
---

# Diagnosing Model Bugs

**Main rule:** read code and form theories freely, but do not claim a cause or a fix until a command shows it. The best evidence is one command that fails with the bug and passes without it. If no such command is practical, for example when the bug appears only after days on a cluster, say so. Then report the cause as a hypothesis, with the evidence for it.

Use the items below that fit the bug. They are not steps.

## Reproduce it cheaply

- **Assert the user's exact symptom.** "Total tracer changes by more than 1e-10 relative" is better than "the run finishes".
- **Restart near the failure.** If a run fails late, start from the last checkpoint before the failure. First confirm that the restarted run still fails.
- **Shrink the case** until it runs fast: coarse grid, few steps, idealized forcing, a tiny network, one time slice of the data.
- **Intermittent failure:** raise the failure rate with more seeds, repeats or load until you can tell a fix from luck.

## Find the cause

- **Find the first bad value, not the last.** For NaN or blow-up, find the first step, field and location. Later values are only consequences.
- **Compare with a known answer:** an analytic or manufactured solution, a conserved quantity, a symmetry, a hand-worked case.
- **Run the same input two ways:** CPU and GPU, `Float32` and `Float64`, one process and many, old version and new version. If it worked before, use `git bisect run`.
- **Judge differences by their growth.** CPU and GPU, or different thread counts, rarely agree bit for bit. A difference that grows faster than round-off explains is a bug.
- **Choose tests that separate theories.** Example: if the time step violates the stability limit, halving it removes the blow-up. If a boundary condition is wrong, halving it changes little, and the first bad values appear next to that boundary.
- **Plot fields and curves.** A grid-scale pattern, a stripe at a process boundary or a shifted coastline is easy to see in a plot and hard to see in a mean.
- **For data, check** units, sign conventions, missing-value codes, dimension order, longitude range, calendar and time zone.

## Training

- **One seed proves nothing.** Run the same set of seeds before and after, and compare the distributions. Set the threshold before you look at the results.
- **"It does not learn":** first separate a bug from poor tuning. Check that the agent beats a random policy on a trivial environment, or that the model can overfit one small batch. If it can't, suspect a bug.

## Slowdowns

Measure a baseline before you change anything. Time the second call, so that compilation is not included, and wait for the GPU to finish before you stop the clock.

## Fix and report

- **Fix the cause, not the symptom.** Clipping values, replacing NaN with zero, adding diffusion, loosening a tolerance or shortening the time step can hide the bug. Use one only if it is the correct numerical treatment, and say why.
- **Rerun the original case,** not only the small one.
- **Tell the user** what the cause was, what shows it, and which earlier results the bug may have affected.
