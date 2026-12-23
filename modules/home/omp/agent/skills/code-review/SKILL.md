---
name: code-review
description: Review a PR, branch, working tree, or changes since a given revision for regressions, security risks, and design flaws.
---

Review the diff yourself. For a branch or PR, compare against the target's merge base (`git diff <base>...HEAD`). For work in progress, include staged, unstaged and relevant untracked files. State the baseline you used; distinguish an invalid ref from an empty diff.

Use the request, linked issue or spec and relevant repository conventions. Without a separate spec, proceed from the diff, callers and tests. Label inferred intent. Follow changed values across the boundaries where their meaning, ownership or lifetime changes. Look for a concrete input or sequence that breaks a contract, including on failure or during migration.

Lead with blockers. Give a location, trigger and consequence for each bug, security exposure or design flaw that makes the change unsafe to ship. Separate non-blocking suggestions. When a change spreads one invariant across modules, [smells.md](smells.md) can help explain the cost; a smell alone is not a finding. Leave formatting to tooling. If nothing blocks the change, say so and note any material gaps in verification.

On re-review, check the original findings and risks introduced by the fix. Aim to converge in about two rounds. If each patch reveals another exception, identify the assumption that keeps failing and recommend revisiting the design rather than adding another special case.
