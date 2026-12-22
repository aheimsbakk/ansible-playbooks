---
topic: "libvirt_provision role needs 2.1.1 for remote URIs"
importance: high
category: warning
tags: [libvirt, roles, virt-install, molecule]
created: 2026-12-22T13:37:15Z
model: qwen3.8-flash-next-unsloth-ud-q3_k_xl
---

Version 2.0.2 fails over a `qemu+ssh` URI with "Could not start storage pool: cannot open directory '/var/lib/libvirt/boot'" because virt-install uploads the cloud-init seed there. 2.1.0+ builds a seed ISO with `xorriso` and uploads it to the storage pool instead, so the controller needs `xorriso` installed. Destroy logic must also delete the `<name>-seed.iso` volume, not just the disk.
