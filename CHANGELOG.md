# Changelog

All notable changes to this repository are documented here. The format
follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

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
