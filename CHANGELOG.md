# Changelog

All notable changes to this repository are documented here. The format
follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [0.2.3] - 2026-12-30

- **why:** Memory had filled up with durable documentation that no contributor would read, so the protocol now sends each fact to the document that owns it
- **model:** qwen3.8-flash-next-unsloth-ud-q3_k_xl
- **tags:** memory, adr, docs, agent-rules

### Changed

- `.opencode/skills/memory/SKILL.md`: memory keeps user preferences and short-lived session context only. Every other fact routes to its owning document: `README.md`, `CONTRIBUTING.md`, `CODEBASE.md`, `BLUEPRINT.md`, or an ADR in `docs/adr/`
- Memory `category` no longer accepts `decision`. Transient entries must set `expires`; preference entries must not, so they stay valid
- The load step reads `docs/adr/README.md` beside `docs/memory/INDEX.md`, and states that `AGENTS.md`, `opencode.json`, and everything under `.opencode/` are re-downloaded by `.opencode/update.sh`, so writes belong in project-owned files
- The libvirt pre-flight check moved from `AGENTS.md` to `CONTRIBUTING.md` → Molecule → Pre-flight check, because `.opencode/update.sh` overwrites `AGENTS.md`. `CODEBASE.md` section 1.1 points at it, and the old instruction to record topology facts in `docs/memory/` is gone: update `CODEBASE.md` instead

### Added

- `docs/adr/README.md`: the ADR index the memory skill reads on load, registering ADR 0001 as accepted
- An ADR procedure in the memory skill: numbering from `docs/adr/README.md`, a fixed template (Context, Decision, Alternatives, Consequences), status values, and `Supersedes:` handling for replaced decisions

## [0.2.2] - 2026-12-30

- **why:** Memory held setup knowledge that a new contributor would never read, and two of the documented setup steps were wrong
- **model:** qwen3.8-flash-next-unsloth-ud-q3_k_xl
- **tags:** docs, memory, contributing, molecule, lint

### Added

- `CONTRIBUTING.md`: controller packages including `xorriso`, the rule that the virtual environment must be built on the machine that runs it, the `uv run` command style, SSH host-key defaults with `ssh-keygen -R` recovery, the `lint.sh` baseline policy, a converge-twice idempotence check, and recovery steps for a missing VM after `molecule create`
- `requirements.yml`: why `aheimsbakk.libvirt_provision` stays at 2.1.1 or newer, and why that makes `xorriso` a controller requirement
- `docs/upstream-findings-libvirt-provision.md`: the three `failed_when: false` teardown tasks in `molecule/k3s/destroy.yml` are approved, with the conditions for removing them
- `docs/memory/archive/.gitkeep`: keeps the archive directory present so `scripts/verify-codebase-sync.sh` can verify it after a prune

### Fixed

- `README.md`: the VM step linked to `provision-k3s-vms.yml`, which does not exist; it now names `provision-vms.yml` and the three files that hold the SSH key paths
- `CONTRIBUTING.md`: setup ran `ansible-galaxy collection install`, which skips the `roles:` block and left a fresh checkout without `aheimsbakk.libvirt_provision`; it now installs roles and collections
- `molecule/k3s/create.yml`: a comment cited `docs/memory` for the role-shadowing reason; the reason is now stated inline and cites `CONTRIBUTING.md`

### Changed

- `README.md`: "Start developing" states what a user needs and points to `CONTRIBUTING.md` instead of repeating the setup commands

### Removed

- 13 entries in `docs/memory/archive/` and their rows in `docs/memory/INDEX.md`. Each one was already covered by `README.md`, `CONTRIBUTING.md`, `CODEBASE.md`, `BLUEPRINT.md`, `AGENTS.md`, ADR 0001, or the upstream findings document

## [0.2.1] - 2026-12-22

- **why:** A silent default to a local hypervisor let runs target the wrong machine, and nothing recorded where the controller actually sits relative to libvirt
- **model:** qwen3.8-flash-next-unsloth-ud-q3_k_xl
- **tags:** libvirt, topology, fail-fast, molecule, docs

### Added

- `AGENTS.md`: a wake-up context check that names the libvirt daemon before any VM work and states which commands follow the connection URI and which only see the controller
- `BLUEPRINT.md` section 10.1 and `CODEBASE.md` section 1.1: the controller-to-hypervisor path, including guest source NAT that makes `192.168.122.1` the address the guests see
- Memory entry for the containerised controller and its remote hypervisor

### Fixed

- `molecule/k3s/create.yml`, `molecule/k3s/destroy.yml`, and `provision-vms.yml` stop with a clear message when `LIBVIRT_DEFAULT_URI` is unset, instead of defaulting to `qemu:///system` and reporting success against the wrong hypervisor
- `provision-vms.yml` passes `libvirt_provision_connection` explicitly rather than relying on the vendored role default

### Changed

- `CONTRIBUTING.md` and `README.md`: export the connection URI first, confirm the target with `virsh --connect`, and note that only libvirt-aware commands observe the hypervisor

## [0.2.0] - 2026-12-22

- **why:** Give the operator a kubeconfig without opening the API port, and close the security gaps found while testing the new tool against the molecule cluster
- **model:** qwen3.8-flash-next-unsloth-ud-q3_k_xl
- **tags:** kubemint, credentials, security, rbac, docs

### Added

- `kubemint.sh`: `create` applies a ServiceAccount and its ClusterRoleBinding, `token` mints a token (one hour by default) and writes the kubeconfig, `delete` removes both objects, and `-n` does a dry run of any command
- `README.md`: a "Cluster credentials" section with the three commands and the caveat that port 6443 is reachable only from cluster addresses
- `BLUEPRINT.md`: the credential-tooling component, contract 8.6, and the rule that minted kubeconfigs are written mode 0600
- Memory entries for the accepted `destroy.yml` teardown workaround, host-key checking defaults, cluster-only API access, and the `kubemint.sh` design

### Fixed

- `kubemint.sh` rejects service account names, namespaces, durations, ports, and ssh targets outside a known character set, so the remote shell cannot interpret them as commands
- kubeconfig files are created mode 0600, including when overwriting an existing file
- an unreachable host is reported as an ssh failure instead of a missing ServiceAccount
- `delete` checks what exists without printing kubectl errors and exits 0 when there is nothing to remove

### Security

- Local validation before any remote call closes the path where a crafted service-account name ran commands as root on the API node

### Removed

- Permanent `kubernetes.io/service-account-token` support: deleting the secret never revoked the token, and those credentials never expired

## [0.1.1] - 2026-12-22

- **why:** Give the repository a written architecture and a machine-checked file map, so changes land against a stated design instead of guesswork
- **model:** qwen3.8-flash-next-unsloth-ud-q3_k_xl
- **tags:** docs, architecture, codebase, tooling, sync

### Added

- `BLUEPRINT.md`: system goals, component hierarchy, data flows, state ownership, entry-point contracts, and external dependencies; Kubernetes manifests declared parked
- `CODEBASE.md`: annotated directory tree as the single list of owned paths, plus stack, naming conventions, and language rationale
- `scripts/verify-codebase-sync.sh`: parses that tree, checks every listed path, warns inside `git-ignored` subtrees, and fails when a tracked root-level file is missing or a line lacks a tree marker
- Memory entries for the documentation contract and for legacy playbook lint debt

### Changed

- `CONTRIBUTING.md`: documents the sync check and requires updating the tree after any file add, move, or delete

## [0.1.0] - 2026-12-22

- **why:** Make the k3s homelab reproducible: one Python environment to set up, and a molecule scenario that builds, provisions, and tears down the virtual machines on demand
- **model:** qwen3.8-flash-next-unsloth-ud-q3_k_xl
- **tags:** molecule, k3s, libvirt, uv, tooling

### Added

- Molecule `k3s` scenario: `molecule/k3s/create.yml` boots the VMs defined in `hosts-k3s.yml`, `converge.yml` runs `provision-k3s.yml` against them, `destroy.yml` removes domains, disks, and cloud-init seeds
- `molecule/k3s/roles` symlink to `roles/`, so the scenario always loads the repository copy of `aheimsbakk.libvirt_provision`
- `scripts/bump-version.sh` and `scripts/validate-changelog.sh` for releases, plus `CONTRIBUTING.md` for setup and tooling
- Agent and decision records: `AGENTS.md`, `.opencode/` agents and skills, `docs/adr/0001-kiss-and-fail-fast-in-ansible.md`, `docs/memory/`, `docs/upstream-findings-libvirt-provision.md`

### Changed

- Python environment is a `uv`-managed `.venv` from `requirements.txt`, replacing pipenv
- `ansible.cfg` keeps collections inside the project at `./collections`
- `requirements.yml` moved to the repository root and pins `aheimsbakk.libvirt_provision` to 2.1.1
- k3s pinned to `v1.37.4+k3s1` in `group_vars/k3s.yml`

### Fixed

- `molecule login` resolves SSH port and key from the inventory vars `ansible_port` and `ansible_ssh_private_key_file`
- Pinning `libvirt_provision` to 2.1.1 avoids the 2.0.2 `virt-install --cloud-init` failure against a remote libvirt URI

### Removed

- `Pipfile`, `Pipfile.lock`, and `.env`, unused after the switch to `uv`
