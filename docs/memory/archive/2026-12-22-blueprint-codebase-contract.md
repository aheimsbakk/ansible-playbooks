---
topic: "BLUEPRINT.md and CODEBASE.md are the architecture contract"
importance: high
category: decision
tags: [docs, blueprint, codebase, sync, adr]
created: 2026-12-22T14:40:00Z
model: qwen3.8-flash-next-unsloth-ud-q3_k_xl
---

The repo now carries `BLUEPRINT.md` (language-neutral architecture) and
`CODEBASE.md` (physical file mapping). Kubernetes manifests under `files/`
are deliberately parked: not specified in the blueprint.

The annotated directory tree inside the `path-tree:start` / `end` markers of
`CODEBASE.md` is the single list of owned paths. No separate registry is
kept — a second list went stale immediately and duplicated the tree.
`scripts/verify-codebase-sync.sh` parses the tree characters to rebuild full
paths, fails on listed paths that do not exist and on tracked root-level
files missing from the tree, and warns (exit 0) inside subtrees annotated
`git-ignored`, because those appear only after
`ansible-galaxy install -r requirements.yml`.

After any file add, move, or delete: edit the tree, then run the script.
Tree rules: one entry per line, directories end with `/`, text after the
name is an ignored annotation.
