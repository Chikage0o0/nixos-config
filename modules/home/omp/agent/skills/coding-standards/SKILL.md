---
name: coding-standards
description: Engineering quality standards and pre-commit diff review. Load before implementing or finalizing public APIs, persistent schemas, multi-file logic, concurrency, error boundaries, or non-trivial uncommitted diffs.
---

On-demand engineering standards and pre-commit quality gate for non-trivial code changes. Repository-documented rules (`CODING_STANDARDS.md`, `CONTRIBUTING.md`, linter configs) always override generic defaults below.

## 1. Pre-edit invariants

Before writing code:

- **Call-chain SSOT audit**: Trace callers, host layers, and shared modules for existing normalization, validation, mapping, routing, clamping, or error-translation logic. Extend or reuse the single source of truth instead of adding a parallel implementation in a leaf adapter.
- **Lock invariants**: Identify the state, ordering, idempotency, backward-compatibility, and failure-mode invariants that must hold after the change.

## 2. Implementation standards

Apply to every changed symbol and boundary:

- **Public API contracts**: Document preconditions, parameters, return values, side effects, and error/exception behavior on every added or modified public function, endpoint, or exported type (using the repo's doc convention).
- **Comments for constraints**: Express control flow through naming and structure; use comments to record non-obvious constraints, invariants, and tradeoffs.
- **Boundary validation & error discipline**: Validate untrusted external inputs at boundaries (types, bounds, `null`/`NaN`/empty/encoding edge cases). Propagate or translate errors explicitly, separating local/caller errors (e.g., serialization, bad input) from upstream/IO failures.
- **Resource & concurrency safety**: Bound concurrency, memory growth, timeouts, and retries (idempotent operations only); release handles, locks, and listeners deterministically on error paths.
- **Contract & doc sync**: Update related docs, schemas, and caller tests in the same change whenever behavior, CLI flags, configs, or contracts change.

## 3. Verification & pre-commit review

1. **Mechanical gates first**: Run LSP diagnostics, typecheck, linter, and targeted tests covering modified files and affected callers.
2. **Fresh-context review on non-trivial diffs**: When uncommitted changes touch ≥3 files, alter public contracts/schemas, or modify core logic, concurrency, or security paths, spawn a `reviewer` subagent (fresh context; configured `@slow` role) against `git diff` (and `git diff --cached` if staged) covering two axes:
   - **Correctness & Standards**: bugs, missed edge cases, invariant violations, duplicated logic, missing API contract docs, and structural smells.
   - **Scope & Spec**: missing requirements or unrequested scope creep.
3. Resolve valid findings before delivery, or report any explicitly deferred item with its risk and rationale.
