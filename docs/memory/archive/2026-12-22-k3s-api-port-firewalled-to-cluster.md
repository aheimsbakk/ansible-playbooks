---
topic: "k3s API port 6443 is firewalled to cluster addresses only"
importance: medium
category: fact
tags: [k3s, firewall, ufw, kubeconfig, molecule-k3s]
created: 2026-12-22T15:58:00Z
model: qwen3.8-flash-next-unsloth-ud-q3_k_xl
---

`ufw` on the k3s control plane allows 6443/tcp only from 192.168.122.11, .21,
.22, and 10.42.0.0/16, so `kubectl` from the controller fails with
"connection refused" even though ssh to the nodes works. Test any minted
kubeconfig from a cluster node, for example copy it to k3s-n1 and run
`kubectl auth whoami` there, or expect 403/200 only from inside the cluster.
