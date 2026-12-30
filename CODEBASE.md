# Codebase

Physical mapping of the architecture in `BLUEPRINT.md` to files in this
repository. The directory tree below is the single list of owned paths:
`scripts/verify-codebase-sync.sh` parses it and fails when a listed path
disappears or when a tracked root-level file is missing from it. Update the
tree whenever a file is added, moved, or deleted, then run that script.

## 1. Stack

| Concern | Choice |
|---|---|
| Automation language | YAML playbooks and inventories, executed by ansible-core 2.21 |
| Controller runtime | Python 3.13 virtual environment, created and managed by `uv` |
| Dependency manifests | `requirements.txt` (Python packages), `requirements.yml` (roles and collections) |
| Vendored content | `roles/` and `collections/`, populated by `ansible-galaxy`, git-ignored |
| Test harness | molecule 26, delegated driver, ansible-native scenario |
| Lint | yamllint, ansible-lint (production profile) |
| Auxiliary code | One Python filter plugin, three shell scripts |
| Kubernetes manifests | Parked; see `BLUEPRINT.md` section 2 |

### 1.1 Controller to hypervisor path

| Fact | Value on this checkout |
|---|---|
| Operator shell | A container on a LAN machine, not the hypervisor |
| Hypervisor transport | `LIBVIRT_DEFAULT_URI`, for example `qemu+ssh://<user>@host.containers.internal/session`; a local hypervisor would use `qemu:///system` |
| Variable required | Yes. `molecule/k3s/create.yml`, `molecule/k3s/destroy.yml`, and `provision-vms.yml` assert it and stop when unset |
| Source address the guests see | `192.168.122.1`, the libvirt bridge gateway, because guest egress is source-NATed. Guest firewall rules cannot match a LAN address of the controller |
| URI-aware commands | `virsh`, `virt-install`, `community.libvirt` modules. Everything else (`ip`, `ss`, `systemctl`, paths) reports on the container |
| Pre-flight check | `CONTRIBUTING.md` → Molecule → Pre-flight check. Name the daemon with `virsh --connect` before trusting any listing, and update this section when observed facts differ |

## 2. Directory tree

Tree rules, enforced by `scripts/verify-codebase-sync.sh`:

- One entry per line. Directories end with `/`.
- Every content line must carry a tree marker (`├──` or `└──`); an entry
  without one is reported as unparsed rather than skipped.
- Text after the name is an annotation, ignored by the checker.
- An annotation containing `git-ignored` makes that entry and everything
  below it optional: the checker warns instead of failing, because that
  content appears only after `ansible-galaxy install -r requirements.yml`.

<!-- path-tree:start -->
```text
.
├── .ansible-lint                        ansible-lint rules: skips experimental and no-handler
├── .gitignore                           excludes venv, vendored roles, collections, todo.txt
├── .yamllint                            yamllint settings and ignore list
├── AGENTS.md                            agent workflow rules and blueprint requirements
├── BLUEPRINT.md                         language-neutral architecture specification
├── CHANGELOG.md                         release history, Keep a Changelog format
├── CODEBASE.md                          this file: path mapping and conventions
├── CONTRIBUTING.md                      developer setup, scripts, release workflow
├── README.md                            user documentation
├── VERSION                              single repository version
├── ansible.cfg                          default inventory, roles_path, collections_path, ssh args
├── kubemint.sh                          operator tool: ServiceAccount, ClusterRoleBinding and short-lived kubeconfig over ssh
├── lint.sh                              runs yamllint over *.yml and ansible-lint over playbooks
├── opencode.json                        agent tool configuration
├── requirements.txt                     Python packages for the controller venv
├── requirements.yml                     pinned roles and collections to vendor
│
├── hosts-k3s.yml                        development inventory: VM specs and k3s groups
├── hosts/                               default inventory source from ansible.cfg
│   ├── all.yml                          production hosts, groups, host vars (vault-encrypted)
│   ├── bootstrap                        Raspberry Pi bootstrap address range
│   ├── k3s                              empty k3s_cp and k3s_node skeleton for production
│   ├── localhost.yml                    controller as a managed host
│   └── restic                           backup group plus restic and rclone version pins
├── group_vars/                          variables by inventory group
│   ├── base.yml                         base-host secrets (vault-encrypted)
│   ├── fail2ban.yml                     jail definitions: sshd and recidive
│   ├── k3s.yml                          cluster and k9s version pins
│   ├── piscreen/                        variables for the piscreen group
│   │   └── gpiocmd.yml                  LCD GPIO command defaults
│   └── podman.yml                       systemd unit generator options
├── host_vars/                           per-host overrides
│   ├── hole.lan/                        overrides for one Pi
│   │   └── gpiocmd.yml                  GPIO commands for that host
│   ├── kube1.lan.yml                    production control-plane overrides
│   └── nuc.lan.yml                      production NUC overrides
│
├── base.yml                             playbook: base OS configuration for group base
├── deployments.yml                      playbook: ship manifests to the cluster
├── desktop-chrome.yml                   playbook: Chrome setup on Fedora desktops
├── desktop-debian.yml                   playbook: Debian family desktop setup
├── desktop-fedora.yml                   playbook: Fedora desktop setup
├── desktop-ubuntu.yml                   playbook: Ubuntu desktop setup
├── fail2ban.yml                         playbook: ban protection for group fail2ban
├── forgejo-runner.yml                   playbook: CI runner host setup
├── pi-pihole.yml                        playbook: Pi-hole and DNS on a Raspberry Pi
├── pi-screen.yml                        playbook: Pi with an Adafruit LCD
├── pi-ubuntu-bootstrap.yml              playbook: bootstrap a Ubuntu Raspberry Pi
├── provision-k3s.yml                    playbook: firewall, NFS, k3s install and upgrade
├── provision-podman-pods.yml            playbook: podman plus systemd pod workloads
├── provision-vms.yml                    playbook: VM lifecycle through the external role
├── restic.yml                           playbook: backup through the external role
├── toolbox.yml                          playbook: Fedora toolbox packages
│
├── filter_plugins/                      custom Jinja filters
│   └── systemd_filter.py                systemd_escape filter for unit names
├── templates/                           templates referenced by root playbooks
│   └── sshnotif                         login notification script installed by base.yml
├── files/                               static content distributed to hosts
│   ├── base/                            parked Kubernetes manifest bases
│   ├── deployment/                      parked Kubernetes deployment overlays
│   ├── dev/                             parked development environment overlay
│   ├── production/                      parked production environment overlay
│   ├── departure.sh                     helper script copied to hosts
│   ├── git-touch.sh                     helper script copied to hosts
│   └── podman/                          pod definitions for provision-podman-pods.yml
│       ├── cdi/                         container device interface definitions
│       │   └── intel.yaml               Intel GPU access
│       ├── jellyfin.yml                 Jellyfin pod definition
│       ├── ollama.yml                   Ollama pod definition
│       └── uptime-kuma.yml              Uptime Kuma pod definition
├── roles/                               vendored roles, git-ignored, from requirements.yml
│   ├── aheimsbakk.libvirt_provision/    VM creation, pinned 2.1.1
│   └── aheimsbakk.restic_backup/        backup, pinned 1.2.1
├── collections/                         vendored collections, git-ignored, from requirements.yml
│
├── molecule/                            test scenarios
│   └── k3s/                             development cluster lifecycle scenario
│       ├── collections.yml              symlink for the galaxy dependency step
│       ├── converge.yml                 boot check, then imports provision-k3s.yml
│       ├── create.yml                   build VMs from hosts-k3s.yml, assert domains exist
│       ├── destroy.yml                  power off, undefine, delete disk and seed volumes
│       ├── molecule.yml                 scenario config, connection vars, sequences
│       ├── requirements.yml             symlink for the galaxy dependency step
│       └── roles                        symlink to ../../roles, blocks home-dir shadowing
│
├── scripts/                             repository tooling
│   ├── bump-version.sh                  semver bump of VERSION
│   ├── validate-changelog.sh            changelog structure and version match
│   └── verify-codebase-sync.sh          checks this tree against the working copy
├── docs/                                decisions and findings
│   ├── adr/                             architecture decision records
│   │   ├── README.md                    ADR index: number, title, status, file
│   │   └── 0001-kiss-and-fail-fast-in-ansible.md   plain code, visible failures
│   ├── memory/                          session memory
│   │   ├── INDEX.md                     memory lookup table
│   │   └── archive/                     dated memory entries; .gitkeep keeps the empty dir tracked
│   └── upstream-findings-libvirt-provision.md      role defects to fix upstream
├── artifacts/                           static assets shipped to services
│   ├── README.md                        what these artifacts are and where they came from
│   ├── grafana-details.json             dashboard imported by the Grafana deployment
│   └── grafana-overview.json            dashboard imported by the Grafana deployment
│
└── .opencode/                           agent configuration
    ├── RULES.md                         project constraints
    ├── agents/                          agent definitions
    │   ├── facts.md                     fact-checking agent
    │   ├── linux-expert.md              systems agent
    │   ├── reflect.md                   review agent
    │   └── vibe.md                      pair-programming agent
    ├── skills/                          loaded skills
    │   ├── clear-language/              plain-language writing rules
    │   ├── clear-language-norwegian/    Norwegian klarspråk rules
    │   ├── memory/                      project memory protocol
    │   ├── todo-txt/                    task list protocol
    │   └── wrap-up/                     release ceremony protocol
    └── update.sh                        refreshes agents and skills from upstream
```
<!-- path-tree:end -->

## 3. Blueprint component → paths

Components are listed in `BLUEPRINT.md` section 4. Individual playbook files
are annotated with their concern in the tree above, so this table maps each
component only to its directory or config file.

| Blueprint component | Where it lives |
|---|---|
| Configuration root | `ansible.cfg`, `.yamllint`, `.ansible-lint`, `requirements.txt`, `requirements.yml`, `VERSION` |
| Inventory layer | `hosts/`, `hosts-k3s.yml`, `group_vars/`, `host_vars/` |
| Domain playbooks | root `*.yml` playbooks, one file per concern |
| Shared plugins | `filter_plugins/` |
| Content distributed to hosts | `files/`, `templates/`, `artifacts/` |
| External roles | `roles/`, vendored from `requirements.yml` |
| Test harness | `molecule/k3s/` |
| Documentation layer | `README.md`, `CONTRIBUTING.md`, `docs/` |
| Release tooling | `scripts/`, `CHANGELOG.md` |
| Agent tooling | `AGENTS.md`, `.opencode/`, `opencode.json` |

## 4. Entry points

Runnable files, exact paths. Usage and arguments live in
`CONTRIBUTING.md`; this table only records what can be started.

| Entry point | Kind |
|---|---|
| `ansible-playbook` with `base.yml`, `provision-k3s.yml`, `provision-podman-pods.yml`, `provision-vms.yml`, `deployments.yml`, `fail2ban.yml`, `forgejo-runner.yml`, `restic.yml`, `pi-pihole.yml`, `pi-screen.yml`, `pi-ubuntu-bootstrap.yml`, `desktop-chrome.yml`, `desktop-debian.yml`, `desktop-fedora.yml`, `desktop-ubuntu.yml`, `toolbox.yml` | playbook |
| `hosts-k3s.yml` | inventory passed with `-i`; `hosts/` is the default inventory |
| `molecule/k3s/molecule.yml` | molecule scenario, selected with `--scenario-name k3s` |
| `lint.sh` | lint wrapper |
| `kubemint.sh` | operator tool for cluster credentials over ssh: `create`, `token`, `delete` |
| `scripts/bump-version.sh`, `scripts/validate-changelog.sh`, `scripts/verify-codebase-sync.sh` | release and documentation tooling |

No long-running process, server, or daemon lives in this repository.

## 5. Naming conventions

- Files and directories: kebab-case, except vendored role directories, which
  keep their Galaxy names (`aheimsbakk.libvirt_provision`).
- Inventory groups: snake_case (`k3s_cp`, `k3s_node`); development host names
  are hyphenated short names (`k3s-cp1`), production hosts use DNS names
  (`kube1.lan`).
- Variables: prefix with the owning domain (`k3s_`, `fail2ban_`,
  `libvirt_provision_`, `restic_backup_`). Harness-only variables use `k3s_`.
- Tasks: full module name (`ansible.builtin.`), name string that states the
  outcome, never the module.
- Playbooks: verb or domain noun at repository root, one concern each.

## 6. Language rationale

- **YAML everywhere else.** The runtime is Ansible, so playbooks, inventories,
  and variable files are YAML by platform requirement. Playbooks stay flat:
  ordered task lists with explicit `when` conditions instead of nested role
  parameter indirection, per ADR 0001.
- **Python only in `filter_plugins/systemd_filter.py`.** Unit-name escaping
  must match `systemd-escape` exactly; no built-in filter or collection plugin
  provides it, so the logic lives in one small filter rather than in shell
  calls inside tasks.
- **Shell only for tooling.** `lint.sh` and the three scripts wrap commands
  with no branching worth a higher-level language. They run under
  `bash`/`sh` with `set -euo pipefail` and are the only place command
  sequencing lives.
- **Dependencies pinned twice, by manager.** Python packages in
  `requirements.txt` with compatible-release ranges; roles and collections in
  `requirements.yml` with exact or ranged versions. The venv must be created
  with `--system-site-packages` because `community.libvirt` imports the
  distribution's `libvirt` bindings, which cannot be installed through pip.
- **Roles are vendored, not edited.** `roles/` is git-ignored and rebuilt from
  `requirements.yml`. Fixes to vendored roles go upstream
  (`docs/upstream-findings-libvirt-provision.md`), never into the checkout.
- **Single version.** One `VERSION` file for the whole repository; there is no
  package published from it, so no per-component versioning exists.
