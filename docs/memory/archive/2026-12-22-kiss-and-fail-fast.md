---
topic: "Ansible code must be KISS and fail fast"
importance: high
category: preference
tags: [ansible, style, error-handling, adr]
created: 2026-12-22T14:08:10Z
model: qwen3.8-flash-next-unsloth-ud-q3_k_xl
---

User rule, recorded as ADR 0001 in `docs/adr/`. Keep Ansible code plain: direct tasks, built-in modules, no indirection chains. Never write blanket `failed_when: false` or `ignore_errors`; scope any tolerance to the one genuinely optional task, use `rescue` for fallbacks, and add post-condition assertions when depending on third-party roles. Apply this to all new or changed tasks and review existing code against it when touched.
