---
topic: "Stale ~/.ansible/roles copies shadow repo roles"
importance: high
category: warning
tags: [ansible, roles, molecule, shadowing]
created: 2026-12-22T13:37:15Z
model: qwen3.8-flash-next-unsloth-ud-q3_k_xl
---

Ansible's fallback role path includes `~/.ansible/roles`, and molecule runs playbooks from the scenario directory, so a relative `roles_path = roles` can miss the repo copy and pick up an outdated one installed there earlier. A stale 2.0.2 ran even after force-reinstalling 2.1.1 into `./roles`. Keep `~/.ansible/roles` clean of repo-managed roles; the molecule k3s scenario resolves the role by absolute path via `MOLECULE_PROJECT_DIRECTORY` to defeat this.
