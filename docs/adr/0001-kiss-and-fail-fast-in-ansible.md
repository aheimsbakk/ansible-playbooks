# ADR 0001: Ansible code stays simple and fails fast

- Status: accepted
- Date: 2026-12-22

## Context

Building the molecule `k3s` scenario exposed how badly silent
failures hurt us. The `aheimsbakk.libvirt_provision` role wraps
`virt_install` and `virt` tasks in `failed_when: false`, so
`molecule create` reported success while no VMs existed on the host.
We only caught it by checking `virsh list` by hand, and had to add an
external assertion in `molecule/k3s/create.yml` to detect it from
then on. Complex, indirect code had the same effect: every extra
layer of role variables and reused blocks makes the real failure
harder to see and slower to find.

## Decision

Ansible code in this repository follows two rules.

**KISS.** Prefer the plainest thing that works: direct tasks over
deep role/variable indirection, built-in modules over custom
plugins, explicit values over chains of `combine()` and
`default()`. If a reader needs more than one file to understand what
a task does, simplify it.

**Fail fast.** Errors surface immediately, at the task that caused
them:

- No blanket `failed_when: false`. Tolerate errors only where an
  operation is genuinely optional, and scope the tolerance to that
  one task.
- `ignore_errors` is not a design pattern. Use `rescue` with a clear
  message when a fallback exists.
- When a task's success cannot be trusted (third-party roles, raw
  commands), assert the outcome afterwards.

## Consequences

- Failures point at the broken task instead of hiding until the next
  manual inspection.
- Post-condition assertions are mandatory when we depend on code we
  do not control, such as third-party roles.
- Third-party code that violates these rules gets written up in
  `docs/upstream-findings-*.md` and fixed upstream, not silently
  patched here.
