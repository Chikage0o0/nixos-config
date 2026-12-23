---
name: coding-standards
description: Use when implementing or reviewing shared logic, public APIs, persistent data, concurrency or failure handling.
---

Trace the affected path from input to consumers. Find where the business rule belongs and fix it there. Derive downstream values from that single source of truth so callers cannot drift apart.

Use the repository's vocabulary and the simplest design that protects the invariant. A new abstraction earns its cost when it hides real complexity or keeps a risky decision in one place. Keep transport and storage details behind narrow interfaces.
When choosing or adding a dependency, consult [dependencies.md](dependencies.md) for version, compatibility and approval guidance.

Validate untrusted input at the boundary. Preserve security controls and make failures diagnosable without exposing secrets. Where work can overlap or fail partway, decide who owns cleanup and what a retry will observe. Measure representative workloads before optimizing.

Change internal contracts and callers together. When versions coexist, plan for existing data and clients before retiring the old path. Test behavior a consumer can observe, especially where a plausible regression would pass the happy path. Match verification depth to the cost of a missed failure.
