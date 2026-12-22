---
topic: "This controller is a container; libvirt is a remote host over ssh"
importance: high
category: fact
tags: [libvirt, topology, virsh, molecule-k3s, environment]
created: 2026-12-22T17:05:00Z
model: qwen3.8-flash-next-unsloth-ud-q3_k_xl
---

`LIBVIRT_DEFAULT_URI` points at `qemu+ssh://<operator>@host.containers.internal/session`,
so the hypervisor is the machine hosting this container, not the container.
Guests live on the libvirt bridge `192.168.122.0/24` and reach the LAN through
source NAT, so anything they log shows the bridge gateway `192.168.122.1` as
the source, never the controller's own `192.168.1.x` address.

Only libvirt-aware commands follow the URI: `virsh`, `virt-install`, and
`community.libvirt`. `ip`, `ss`, `systemctl`, and filesystem paths describe the
container, so never mix them with `virsh` output and read the result as one
system. `virsh` never prints the URI it used, so always pass
`--connect "$LIBVIRT_DEFAULT_URI"` before trusting an empty listing.
