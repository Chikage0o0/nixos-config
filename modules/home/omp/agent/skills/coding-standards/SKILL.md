---
name: coding-standards
description: Engineering standards for maintainable software. Use when implementing or reviewing non-trivial changes, shared logic, public APIs, persistent schemas, concurrency, or failure handling.
---

Follow repository conventions. Prioritize correctness, maintainability, and verifiability.

## Design and implementation

- Trace callers, data flow, and existing implementations before editing. Identify business invariants. Fix defects where they originate and reuse or extend the single source of truth.
- Choose the simplest design that meets current requirements. Avoid speculative abstractions, unused extension points, and duplicate implementations.
- Give modules clear responsibilities, narrow interfaces, and explicit dependency directions. Separate business rules from external systems, storage, and transport details.
- Use established names and domain terms. Express intent through structure. Use comments to explain non-obvious constraints, rationale, and tradeoffs.
- Remove code, configuration, and branches made obsolete by the change. Keep unrelated refactoring separate.

## Contracts and evolution

- Treat public APIs, configuration, protocols, persisted data, and observable behavior as contracts. Check compatibility with existing callers and data.
- Migrate internal interfaces and their callers together when possible. For independent consumers or coexisting versions, stage the migration and define when to retire the old path.
- Before adding a dependency, assess existing capabilities, maintenance status, adoption costs, and upgrade risks. Avoid heavyweight dependencies for simple tasks.

## Reliability and performance

- Validate external input at trust boundaries and preserve existing security controls. Make errors explicit. Avoid silent failures and fallbacks that mask root causes.
- Account for timeouts, cancellation, repeated execution, races, and partial failures. Bound resource use and release resources on every exit path.
- Avoid unnecessary computation, copying, allocation, and repeated I/O. Base optimizations on measurements of representative workloads.
- Make critical operations and failures traceable and diagnosable without logging sensitive data.

## Verification and delivery

- Test observable behavior and key invariants, not implementation details. For bug fixes, prioritize tests that would catch the regression.
- Verify affected callers, edge cases, and failure paths. Update relevant contracts, documentation, and tests together.
- Scale review depth to risk and avoid duplicate reviews. Report what remains unverified, residual risks, and any recovery steps needed.
