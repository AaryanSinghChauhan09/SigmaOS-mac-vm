# SigmaOS-mac-vm — Status, Connections & AI Agent Development Rules

> **Last Inspected:** 2026-12-08 | **Component ID:** `sigmaos-mac-vm` | **License:** `GPL-3.0-or-later`

## 1. Current Working Status

- **Description:** macOS virtual-machine support for SigmaOS — guest tooling and images
- **Working State:** **Implemented & Tested**
- **Component Metadata:** Name `sigmaos-mac-vm` · Version `0.1.0` · Kind `component` · Category `sigmaos`
- **Declared Maturity:** `Unspecified` | **Active Registry (`COMPONENTS-ACTIVE.toml`):** No
- **Test Evidence:** 20 dedicated test file(s) under tests/
- **Next Milestone:** Tracked under `## What's next` below
- **Primary Language & Build:** `Shell / Config` (`Makefile`)
- **Codebase Footprint:** 122 source file(s), 21104 non-empty LOC, 30 dedicated test file(s), Unit/Inline Tests: Yes
- **CI Workflows:** `ci.yml`, `guest-desktop.yml`
- **Git State:** Branch `main` · Remote `https://github.com/AaryanSinghChauhan09/SigmaOS-mac-vm.git` · Last Commit: `c8892d7 (2026-12-08) chore: mark shebang scripts executable (fleet exec-bit normalization)` · Dirty Paths: 2

## 2. Connection Status (SigmaOS Fleet Interconnectivity)

- **Provides:** sigmaos-mac-vm
- **Consolidation / Suite Status:** Standalone (not part of a consolidated suite in `CONSOLIDATION.toml`)
- **Fleet Control Plane (`SigmaOS`):** `tools-sigmaos.sh` Present · `AGENTS.md` Present · `COMPONENTS.toml` Registered
- **GitHub Wiki Staging (`wiki/`):** Present & Clean
- **Reverse Dependents (0):** None
- **Declared Dependencies (0, 0 unresolved):**
- None declared (`depends_on = []`).

## 3. AI Agent Rules for Future Development

### 3.1 Core SigmaOS Engineering Rules (Mandatory)

- **No Demo & No Stub:** Every scaffold or placeholder must be upgraded to real, tested, production-ready code. Never leave `todo!()`, `unimplemented!()`, or dummy outputs.
- **SigmaOS Identity Only:** Shipped code, comments, UI strings, and docs must carry SigmaOS identity only — never reference upstream/external project names in shipped code or UI.
- **Verification Gate:** Before marking any change done:
  - Run `bash -n` on every shell script and enforce `set -euo pipefail`.
- **Testing Standard (AAA + FIRST):** Write Fast, Isolated, Repeatable, Self-Validating, Timely tests using Arrange-Act-Assert, including deterministic failure-path tests.
- **Security & Git Hygiene:** Single `main` branch (feature branches only for tested work, merged after tests pass). Never commit secrets/keys/tokens; use env vars or SigmaOS secret manager. Maintain `GPL-3.0-or-later` licensing and SOLID/DRY/KISS/YAGNI principles.
- **Registry Sync:** Keep `COMPONENT.toml` truthful and run `make verify` in `SigmaOS` when changing `[contract]` `provides` or `depends_on`.

### 3.2 Domain-Specific Rules (Containers, Virtualization, Cloud & Observability)

Architectural and reliability patterns inspired by mature open-source components in this domain:

- **Comparable Open-Source Inspirations:** Podman & QEMU/KVM (rootless OCI containers & VM isolation); Kubernetes (declarative reconciliation loops); Prometheus, OpenTelemetry & Vector (metrics & structured logs).

- Default to rootless execution, cgroups v2 resource limits, and minimal container/VM attack surfaces.
- Implement idempotent reconcile loops that converge toward declared state without leaking resources.
- Emit structured logs and bounded-cardinality metrics with correlation IDs.
- Test lifecycle cleanup (tear-down on error), quota enforcement, and telemetry serialization.

## 4. Future Development Plan (Open-Source Inspired Roadmap)

### 4.1 Immediate Actions (Stabilize & Verify)

- [ ] Maintain `cargo test` / CI green status and keep `COMPONENT.toml` & `wiki/` synced with fleet changes.

### 4.2 Architecture & Feature Roadmap (Containers, Virtualization, Cloud & Observability)

1. Support rootless OCI/QEMU isolation, cgroups v2 quotas, and idempotent state reconciliation (Podman/Kubernetes pattern).
2. Emit OpenTelemetry-compatible structured traces and bounded-cardinality metrics.
3. Add lifecycle tear-down, quota-breach, and telemetry serialization tests in CI.

<!-- sigmaos-whats-next:begin -->

## What's next

- **Declared maturity:** `Implemented`
- **Test evidence:** GitHub Actions CI workflow present
- Harden edge cases, extend differential tests against the reference behavior, and wire the component into the ISO image / dependent suites.
- Agent entry points: `AGENTS.md` (rules), `STATUS.md` (current state + fleet connections), `COMPONENT.toml` (contract), `wiki/` (full docs).

<!-- sigmaos-whats-next:end -->
