---
topic: "uv venv replaces pipenv for this Ansible repo"
importance: high
category: decision
tags: [uv, venv, environment, pipenv, libvirt]
created: 2026-12-22T13:06:30Z
model: qwen3.8-flash-next-unsloth-ud-q3_k_xl
---

Create the environment with `uv venv --system-site-packages .venv` and `uv pip install --python .venv/bin/python -r requirements.txt`; pipenv and its files are fully removed. The flag is required: `community.libvirt` modules run `import libvirt`, which only the system `python3-libvirt` provides. Setup ends with `source .venv/bin/activate` and `ansible-galaxy install -fr requirements.yml`.
