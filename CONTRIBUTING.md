# Contributing

Development setup, tooling, and release workflow. Product usage lives in
`README.md`.

## Environment

Python dependencies come from `requirements.txt` and install into a local
`.venv` managed by [uv](https://docs.astral.sh/uv/).

```bash
uv venv --system-site-packages .venv
uv pip install --python .venv/bin/python -r requirements.txt
ansible-galaxy collection install -r requirements.yml
```

`--system-site-packages` is required: the `community.libvirt` modules import
the `libvirt` Python bindings, which only exist in the system interpreter.

Run commands through the virtual environment, for example
`uv run molecule --version` or `.venv/bin/ansible-lint ./*yml`.

Collections install to `./collections` and roles to `./roles`, both set by
`ansible.cfg` and ignored by git. Never install to `~/.ansible/roles`: a
stale copy there shadows the repository version.

## Lint

```bash
./lint.sh
```

Runs `yamllint` over every `*.yml` file and `ansible-lint` over the
top-level playbooks.

## Molecule

The `k3s` scenario manages the development VMs on a libvirt host. That host is
wherever `LIBVIRT_DEFAULT_URI` points, and the variable is required: `create`,
`destroy`, and `provision-vms.yml` all fail when it is unset instead of
guessing. A local hypervisor uses `qemu:///system`; a hypervisor on another
machine uses an ssh transport.

```bash
export LIBVIRT_DEFAULT_URI=qemu+ssh://<user>@<host>/session   # or qemu:///system
virsh --connect "$LIBVIRT_DEFAULT_URI" list --all             # which host, and what runs there
```

Only libvirt-aware commands follow that URI. `ip`, `ss`, `systemctl`, and file
paths describe the machine you are sitting on, which for a containerised
controller is not the hypervisor. See `CODEBASE.md` section 1 for the path this
checkout uses.

```bash
molecule create --scenario-name k3s      # boot the VMs
molecule converge --scenario-name k3s    # install the k3s cluster
molecule login --scenario-name k3s -h k3s-cp1
molecule destroy --scenario-name k3s     # remove VMs, disks, cloud-init seeds
```

VM specs (memory, disk, image, addresses) come from the `localhost` host vars
in `hosts-k3s.yml`. Change them there, not in `molecule/k3s/molecule.yml`.

## Scripts

| Script | Purpose | Usage |
|---|---|---|
| `lint.sh` | Run yamllint and ansible-lint | `./lint.sh` |
| `scripts/bump-version.sh` | Bump the version in `VERSION` | `scripts/bump-version.sh [patch\|minor\|major]` |
| `scripts/validate-changelog.sh` | Check `CHANGELOG.md` structure and that its newest entry matches `VERSION` | `scripts/validate-changelog.sh` |
| `scripts/verify-codebase-sync.sh` | Check that every path in the `CODEBASE.md` tree exists, and that tracked root-level files appear in it | `scripts/verify-codebase-sync.sh` |

`bump-version.sh` treats a missing `VERSION` file as `0.0.0`, so the first
minor bump produces `0.1.0`.

## Release workflow

1. Bump the version once per task: `scripts/bump-version.sh minor`
2. Add a matching entry at the top of `CHANGELOG.md`, with `why`, `model`,
   and `tags` bullets and Keep a Changelog category headings
3. Validate: `scripts/validate-changelog.sh`
4. Commit `VERSION` and `CHANGELOG.md` together with the change they describe

## House rules

`AGENTS.md` and `.opencode/RULES.md` hold the project rules. `docs/adr/`
records accepted architecture decisions; the first one requires plain code
and fast, visible failures in Ansible tasks.

`BLUEPRINT.md` describes the architecture in language-neutral terms,
`CODEBASE.md` maps it to files. After adding, moving, or deleting a file,
update the tree in `CODEBASE.md`, then run
`scripts/verify-codebase-sync.sh`.
