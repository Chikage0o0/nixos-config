---
name: diagnosing-bugs
description: Diagnose failures, intermittent bugs and performance regressions when the user reports broken, unexpected or slow behavior.
---

Start with the reported symptom and the cheapest evidence that distinguishes it from nearby failures. An existing trace, a focused test or a small CLI input may be enough. Follow the failing value through its callers even if you cannot reproduce the whole system. Keep secrets out of commands, logs and artifacts; share only redacted evidence.

Prefer a small repeatable comparison. Replay sanitized input locally, compare good and bad versions, or narrow a known regression range by bisection. For intermittent failures, pin inputs and vary timing or seed to compare failure rates. For slowness, use a representative sample and a timing, profile or query plan. If only a human can trigger the event, [the manual loop template](scripts/hitl-loop.template.sh) can help correlate actions with observations.

Rank plausible causes by evidence and cost to distinguish. For each, predict what would change if it were true. Test the strongest lead independently, varying one factor or probing the boundary where predictions diverge. Proceed without waiting for approval of the ranking; explain the order and what the evidence ruled out in your report.

If repeated probes yield no reliable signal, stop before building a heavy fixture or guessing at a fix. Report what is known, what you tried, what blocks the next decision and which alternative observation or environment could resolve it.

When the cause is clear, fix it at the source. Favor a regression test at the narrowest interface that reproduces the real interaction. Verify against the original symptom where possible, remove temporary instrumentation and harnesses, and distinguish confirmed results from remaining uncertainty.
