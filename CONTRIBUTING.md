# Contributing

Development setup, tooling, and release workflow. Product usage lives in
`README.md`.

## Environment

### Controller packages

Install the libvirt client tools and the system Python bindings that
`community.libvirt` imports:

```bash
sudo apt install -y libvirt-clients virt-install xorriso \
  python3-libvirt python3-lxml
```

The command is for Debian and Ubuntu; everything here is tested on Debian
Trixie. `xorriso` builds the cloud-init seed ISO that
`aheimsbakk.libvirt_provision` uploads to the storage pool. Without it the
`Create VMs` task fails and `molecule create` reports a missing VM.
`python3-libvirt` must come from the distribution, not from pip, which is why
the virtual environment flag below is mandatory.

Add yourself to the `libvirt` group when the hypervisor is the machine you are
sitting on:

```bash
sudo usermod -aG libvirt $USER   # may require a new login
```

On the hypervisor, enable the default network so that the `virbr0` bridge
exists at boot. Development guests attach to `virbr0` on the
`192.168.122.0/24` subnet. Nothing in this repository manages host
networking, and a session connection cannot create bridges: `virt-install`
fails with "bridge virbr0 does not exist" when the host is misconfigured.

### Python environment

Python dependencies come from `requirements.txt` and install into a local
`.venv` managed by [uv](https://docs.astral.sh/uv/).

```bash
uv venv --system-site-packages --python /usr/bin/python3.13 .venv
uv pip install --python .venv/bin/python -r requirements.txt
ansible-galaxy install -fr requirements.yml
```

`--system-site-packages` is required: the `community.libvirt` modules import
the `libvirt` Python bindings, which only exist in the system interpreter.

Build the `.venv` on the machine that runs the commands. A virtual environment
made elsewhere — for example on a host that runs this repository inside a
container — keeps absolute paths to an interpreter that is not there, and
commands fail with `Failed to spawn: molecule`. Delete `.venv` and build it
again in place.

`ansible-galaxy install -fr requirements.yml` installs both sections of that
file: the pinned roles and the collections. `ansible-galaxy collection install`
alone skips the roles, and the molecule scenario then cannot resolve
`aheimsbakk.libvirt_provision`.

Roles land in `./roles` and collections in `./collections`, both set by
`ansible.cfg` and ignored by git. Never install repository roles into
`~/.ansible/roles`. It is Ansible's fallback role path, so an outdated copy
there can run instead of the pinned version, even right after a forced
reinstall into `./roles`.

### Running commands

Run everything through `uv run`, or activate the environment first with
`source .venv/bin/activate`:

```bash
uv run molecule --version
uv run ansible-lint ./*yml
```

Calling `.venv/bin/molecule` directly fails: `molecule --version` runs
`ansible-config` through `PATH` and raises `FileNotFoundError` when the
virtual environment is not on it.

### SSH host keys

Host key checking is already off in every automated path. `ansible.cfg` sets
`-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null` in `ssh_args`,
molecule exports `ANSIBLE_HOST_KEY_CHECKING=False` to the provisioner, and
molecule 26 passes the same two options to `molecule login`. Do not add these
settings again when a host-key warning appears.

Interactive `ssh` to a development VM is a different case. The VMs reuse
`192.168.122.11`, `192.168.122.21`, and `192.168.122.22`, so recreating them
leaves a stale host key and `ssh` refuses to connect. Clear the entry:

```bash
ssh-keygen -R 192.168.122.11
```

`known_hosts` stores hashed host names, so searching it for an address finds
nothing. To avoid the problem, add this to `~/.ssh/config`:

```text
Host 192.168.122.*
    ControlMaster auto
    ControlPath /tmp/ssh-%C
    ControlPersist 1h
    UserKnownHostsFile /dev/null
    StrictHostKeyChecking no
```

## Lint

```bash
./lint.sh
```

Runs `yamllint` over every `*.yml` file and `ansible-lint` over the
top-level playbooks.

`./lint.sh` exits 2 on a clean checkout. `yamllint` is clean; `ansible-lint`
reports pre-existing findings in playbooks that predate the molecule work,
mostly missing fully-qualified module names and task names that do not start
with a capital. The findings concentrate in `pi-ubuntu-bootstrap.yml`,
`pi-pihole.yml`, and `desktop-chrome.yml`, with smaller groups in `toolbox.yml`,
`provision-k3s.yml`, `forgejo-runner.yml`, `desktop-debian.yml`,
`deployments.yml`, and `restic.yml`. A red run is therefore not automatically a
regression; compare against your own files, not the total.

```bash
uv run ansible-lint provision-k3s.yml   # only the files you changed
```

Do not reformat legacy playbooks as a side effect of another task. Fix rules
inside files you already have to change, and note the remaining debt in the
commit body.

## Molecule

The `k3s` scenario manages the development VMs on a libvirt host. That host is
wherever `LIBVIRT_DEFAULT_URI` points, and the variable is required: `create`,
`destroy`, and `provision-vms.yml` all fail when it is unset instead of
guessing. A local hypervisor uses `qemu:///system`; a hypervisor on another
machine uses an ssh transport. `CODEBASE.md` section 1.1 records the path this
checkout uses.

### Pre-flight check

Run both lines before touching libvirt, molecule, or the development cluster:

```bash
export LIBVIRT_DEFAULT_URI=qemu+ssh://<user>@<host>/session   # or qemu:///system
echo "LIBVIRT_DEFAULT_URI=${LIBVIRT_DEFAULT_URI:-<unset>}"
virsh --connect "${LIBVIRT_DEFAULT_URI:?LIBVIRT_DEFAULT_URI is required}" list --all
```

`virsh` never prints the URI it connected to, so an empty listing proves
nothing until the connect line has named the daemon. An unset variable stops
the run here instead of assuming a local hypervisor that may be the wrong one,
or none at all.

Only libvirt-aware commands follow the connection URI: `virsh`,
`virt-install`, and the `community.libvirt` modules. `ip`, `ss`, `systemctl`,
and filesystem paths describe the machine you are sitting on, which for a
containerised controller is not the hypervisor. Never read the two as one
system in a single command line.

When what you observe differs from `CODEBASE.md` section 1.1, update that
section in the same change.

```bash
uv run molecule create --scenario-name k3s        # boot the VMs
uv run molecule converge --scenario-name k3s      # install the k3s cluster
uv run molecule login --scenario-name k3s -h k3s-cp1
uv run molecule destroy --scenario-name k3s       # remove VMs, disks, seeds
```

VM specs (memory, disk, image, addresses) come from the `localhost` host vars
in `hosts-k3s.yml`. Change them there, not in `molecule/k3s/molecule.yml`.

### Check idempotence

A single clean converge is not the full test. Run converge twice: the second
pass must report `changed=0` for every host. That repeat run is the functional
test named in `BLUEPRINT.md` section 9, and a task that still reports a change
on the second pass is a defect.

```bash
uv run molecule converge --scenario-name k3s   # installs
uv run molecule converge --scenario-name k3s   # must report changed=0
```

### When create reports a missing VM

`molecule create` can fail with `VM k3s-cp1 was not created`. That sentence
comes from the assertion at the end of `molecule/k3s/create.yml`, not from
`virt-install`. The provision role runs `community.libvirt.virt_install` under
`failed_when: false`, so the real error stays hidden until you ask for module
output:

```bash
uv run ansible-playbook molecule/k3s/create.yml -v > create.log 2>&1
grep -n -A6 "Create VMs" create.log
```

`create.yml` runs standalone: `playbook_dir` resolves the repository root and
`ansible.cfg` supplies `roles_path`. Write the whole run to a file. A failed
create leaves disk and seed volumes on the hypervisor, and the next run skips
the image import because the volumes already exist, so an unsaved first error
is impossible to recover.

Teardown in `molecule/k3s/destroy.yml` tolerates failures on purpose. Read
`docs/upstream-findings-libvirt-provision.md` before tightening it.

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
