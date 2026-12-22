---
topic: "lint.sh fails on legacy playbooks; treat as pre-existing debt"
importance: medium
category: warning
tags: [lint, ansible-lint, debt, quality-gate]
created: 2026-12-22T14:40:00Z
model: qwen3.8-flash-next-unsloth-ud-q3_k_xl
---

`./lint.sh` exits 2. yamllint is clean. ansible-lint reports about 113
findings, concentrated in `pi-ubuntu-bootstrap.yml` (40), `pi-pihole.yml`
(27), `desktop-chrome.yml` (11), then `toolbox.yml`, `provision-k3s.yml`,
`forgejo-runner.yml`, `desktop-debian.yml`, `deployments.yml`, `restic.yml`.
Dominant rules: missing FQCN, task names not capitalised. This predates the
molecule work, so a red `lint.sh` on an unrelated change is not a
regression. Do not mass-reformat these files as a drive-by; fix rules inside
files you already have to change, and mention remaining debt in the commit
body.
