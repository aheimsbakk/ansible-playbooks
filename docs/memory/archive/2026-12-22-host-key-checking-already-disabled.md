---
topic: "Host key checking is already off in every ansible and molecule path"
importance: medium
category: fact
tags: [ssh, known-hosts, ansible-cfg, molecule, molecule-k3s]
created: 2026-12-22T15:22:37Z
model: qwen3.8-flash-next-unsloth-ud-q3_k_xl
---

Host key verification is disabled four times over: `molecule/k3s/molecule.yml`
exports `ANSIBLE_HOST_KEY_CHECKING=False` to the provisioner; molecule 26 also
writes `host_key_checking = False` into its own generated `ansible.cfg` and
passes `-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null` to
`molecule login`; and `ansible.cfg` line 377 sets the same two options in
`ssh_args` for every ansible run in the repository. Do not add the setting
again when host-key warnings appear.

Only interactive `ssh` from the operator shell is affected, because the static
addresses 192.168.122.11/21/22 keep stale hashed ECDSA entries in
`~/.ssh/known_hosts` after the VMs are recreated. Fix with
`ssh-keygen -R <ip>`; `known_hosts` is hashed, so grep by IP finds nothing.
