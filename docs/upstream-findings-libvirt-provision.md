# Upstream findings: aheimsbakk.libvirt_provision

Findings from building the molecule `k3s` scenario (Dec 2026). All
line references are to the role at tag `2.1.1`, file
`tasks/main.yml`. Upstream:
<https://github.com/aheimsbakk/ansible-role-libvirt-provision>

This repo currently carries workarounds in `molecule/k3s/create.yml`
and `molecule/k3s/destroy.yml`. When these findings are fixed
upstream, the workarounds should be removed and the scenario reduced
to plain role usage.

## 1. `state=absent` does not power off running VMs

Task: `Undefine VMs` (the only task with `when: state == "absent"`).

libvirt refuses to undefine a running domain. The role never issues
`destroy` (power off) first, so tearing down a live VM fails. The task
sets `failed_when: false`, so the run reports success while all VMs
are still running.

Proposed upstream fix: add a task that runs
`community.libvirt.virt` with `command: destroy` for each defined VM
before the undefine task, limited to `state == "absent"`. Errors for
domains that are not running can be ignored there.

## 2. `state=absent` never removes storage volumes

The role creates `<name>.qcow2` disks and, since 2.1.0,
`<name>-seed.iso` cloud-init seeds in the storage pool. No task ever
deletes them. Every full teardown leaks one disk per VM plus one seed
(20 GB in our k3s setup).

Proposed upstream fix: after undefine, run
`virsh vol-delete --pool <pool> <name>.qcow2` and
`virsh vol-delete --pool <pool> <name>-seed.iso` per VM, ignoring
volumes that do not exist. Consider a
`libvirt_provision_remove_volumes: true` default so users can keep
disks on purpose.

## 3. `failed_when: false` hides real provisioning failures

Tasks `Create VMs` and `Undefine VMs` swallow all errors. Callers get
a green play even when nothing was created or removed. This forced us
to add an external assertion in our create playbook (`virsh list
--all --name` after the role) just to detect failure.

Proposed upstream fix: fail the task on error, and keep the
`Result of VM operation` debug output so context is still visible. If
tolerating failures must remain possible, gate it behind a variable
that defaults to failing.

## Verified non-issue

`undefine` always passes the `nvram` flag. Tested against BIOS
(non-UEFI) Ubuntu noble domains on libvirt 11.3: the flag is
tolerated, so this is harmless today.

## Workarounds in this repo

| Finding | Workaround location |
|---|---|
| 1 | `molecule/k3s/destroy.yml` — powers off domains before undefine |
| 2 | `molecule/k3s/destroy.yml` — deletes disk and seed volumes |
| 3 | `molecule/k3s/create.yml` — asserts domains exist after the role |

The `failed_when: false` on all three teardown tasks in
`molecule/k3s/destroy.yml` — power off, undefine, and volume delete — is
deliberate and approved. It is the local tolerance for findings 1 and 2:
libvirt refuses to undefine a running domain, and a volume that was never
created must not abort a teardown. Do not report these three lines as an
ADR 0001 violation, and do not tighten them.

Remove or tighten the workarounds only after the findings are fixed upstream
and the pinned version in `requirements.yml` is bumped. Then re-run the full
molecule cycle, including a second converge that reports no changes, and
update the table above.

For finding 3, read the suppressed error with
`uv run ansible-playbook molecule/k3s/create.yml -v`. `molecule create` does
not show module results, so capture the run to a file: a failed create leaves
the disk and seed volumes behind, and the next attempt skips the image import.
