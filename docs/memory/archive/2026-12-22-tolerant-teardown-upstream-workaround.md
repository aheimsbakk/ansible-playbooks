---
topic: "Tolerant teardown in molecule/k3s/destroy.yml is an accepted workaround"
importance: high
category: decision
tags: [molecule, molecule-k3s, teardown, upstream-workaround, libvirt]
created: 2026-12-22T15:48:34Z
model: qwen3.8-flash-next-unsloth-ud-q3_k_xl
---

The `failed_when: false` on all three tasks in `molecule/k3s/destroy.yml` is
deliberate and user-approved: it is the local workaround for upstream
`aheimsbakk.libvirt_provision` findings 1 and 2 in
`docs/upstream-findings-libvirt-provision.md`, which document that the role
never powers off running domains and never deletes disk or seed volumes. Do
not report it as an ADR 0001 violation or tighten it.

Remove or tighten the workaround only after those findings are fixed upstream
and the pinned role version is bumped, then re-run the full molecule cycle and
update the workaround table in that document.
