# Blueprint: homelab automation repository

Architecture of a hobbyist infrastructure-as-code repository. One operator
runs declarative automation from a single controller machine against physical
servers, Raspberry Pi devices, desktop machines, and virtual machines created
on demand. There is no CI service and no central server; every action starts
from an operator command on the controller.

Language-agnostic by design. Concrete files and their mapping to the
components below live in `CODEBASE.md`.

## 1. System goals

- Describe the whole homelab in version-controlled text: machines, network,
  services, versions, and policies.
- Make every change reproducible: the same command from a clean checkout
  reaches the same end state.
- Allow any unit of automation to run alone or as part of a chain.
- Keep a disposable development cluster (three virtual machines) that can be
  created, provisioned, inspected, and destroyed on demand.
- Fail visibly: an error stops the run at the task that caused it.
- Keep secrets out of plain text and out of logs.

## 2. Parked scope

Kubernetes application definitions (manifest trees, kustomize bases and
environment overlays) are part of the repository but deliberately
**out of scope** for this blueprint: their structure, service graph, and
upgrade policy are not specified here. Only the transport contract that hands
them to a cluster is described (section 8.4).

## 3. Actors and environments

| Actor | Role |
|---|---|
| Operator | Runs commands, owns credentials, reviews every change |
| Controller | Machine holding the checkout, credentials, and automation runtime |
| Managed host | Any target system: server, Raspberry Pi, desktop, or virtual machine |
| Virtualisation host | libvirtd that owns domains, storage pools, and the default bridge |
| External services | OS and container image sources, release archives, backup target |

Environments are selected by an `env` label carried by the inventory
(for example development or production). The label decides which
configuration overlay is handed to a cluster and is never derived from
hostname patterns.

## 4. Component hierarchy

1. **Configuration root** — runtime settings, lint settings, dependency
   manifest, external content requirements. Parent of everything below.
2. **Inventory layer** — host inventory (production, encrypted),
   development virtual-machine inventory, group variable sets, host variable
   overrides.
3. **Domain playbooks** — one file per concern, each an independent entry
   point:
   - base operating system configuration
   - host provisioning on the virtualisation host
   - cluster provisioning
   - pod-runtime and pod workloads on plain hosts
   - cluster application delivery (parked internals)
   - security hardening (ban protection, firewall policy inside cluster play)
   - backup
   - single-board computer setup
   - desktop setup, one file per distribution family
4. **Shared plugins** — one custom name-escaping helper used by systemd unit
   naming.
5. **External roles** — pinned third-party automation for virtual-machine
   creation and for backup; vendored into the checkout, never edited here.
6. **Test harness** — the molecule scenario that owns the virtual-machine
   lifecycle and runs the cluster provisioning code as its main check.
7. **Documentation layer** — user guide, developer guide, architecture
   decisions, memory of past gotchas, upstream defect report.
8. **Release tooling** — version file, changelog, bump and validation
   scripts, path-sync verification script.
9. **Credential tooling** — one operator command that creates the cluster
   identity, mints a short-lived token, and removes both again. It drives
   `kubectl` over ssh instead of the API port.
10. **Agent tooling** — editor/agent rules, skills, and configuration. Not
    part of the runtime; it shapes how changes are made.

## 5. Data flow

**Inventory to action**

1. Operator names an entry point and optionally an inventory.
2. The runtime merges inventory hosts, group variables, host variables, and
   command-line extras into one variable set per host. Precedence:
   extras beat host vars, host vars beat group vars, group vars beat role
   defaults.
3. A playbook resolves its target group, then runs ordered tasks against
   each matched host. Tasks either assert observed state or write desired
   state.
4. Results surface as per-host task outcomes; a failed task stops that host.

**Development cluster lifecycle**

1. Read machine definitions from the development inventory.
2. Create domains on the virtualisation host: image, disk, cloud-init seed,
   network attachment.
3. Assert the domains really exist (the external role cannot be trusted to
   report failure, see section 9).
4. Wait for SSH, then apply base network, firewall, file-sharing, and cluster
   software configuration.
5. Repeat step 4 to prove idempotence; a second run must change nothing.
6. Teardown: power off domains, undefine them, delete disk and seed volumes.
   Teardown must be complete; leaked volumes are treated as a defect.

**Application delivery (transport only)**

Configuration archives are built on the controller, copied to the cluster
control plane, combined with the overlay chosen by the `env` label, applied,
then removed from the target.

## 6. State management

Desired state lives only in the repository. Observed state lives on the
targets. No component keeps a durable state file of its own.

State tree (desired):

- Runtime configuration
  - inventory location, module and role search paths, transport options
- Inventory
  - Production tree: groups, hosts, per-host variables (encrypted)
  - Development tree: virtual-machine specifications plus cluster groups
  - Version pins per domain (cluster version, tool versions, role versions)
- Policy
  - Firewall rules, ban thresholds, hardening switches
- Overlays
  - Per-environment differences, keyed by the `env` label

State tree (observed, not stored here):

- Virtualisation host: defined and running domains, storage volumes
- Managed hosts: installed versions marker files, service units, package
  facts, firewall ruleset
- Test harness: ephemeral instance bookkeeping, regenerated each run,
  disposable at any time

Ownership rules:

- Virtual-machine specifications belong to the development inventory and
  nowhere else. The test harness mirrors only connection details.
- Version pins belong to group variables; playbooks only fall back to
  defaults when a pin is absent.
- Secrets belong to the encrypted inventory and variable files; nothing else
  may hold them.
- Ephemeral harness state must never become the source of truth for anything.

## 7. Persistence

**Virtual-machine specification (abstract schema)**

| Field | Type | Notes |
|---|---|---|
| name | identifier | Used verbatim as domain name and volume name prefix |
| memory | integer MB | Shared default, per-machine override allowed |
| disk | integer GB | Thin-provisioned image backing |
| cpus | integer | Shared default |
| distribution release | identifier | Selects the downloaded cloud image |
| network attachment | list | Bridge name plus device model |
| static addressing | list | Address, gateway, DNS servers, search domain |
| root credentials | secret | Password reference plus operator public key |

**Cluster membership (abstract schema)**

| Field | Type | Notes |
|---|---|---|
| control-plane group | list, at least one | First member is the prime node |
| agent group | list, may be empty | Agents register with the prime node |
| node address | address per host | Used for API, etcd, and firewall rules |
| environment label | enumeration | Selects the delivery overlay |
| version pins | string set | Cluster version, tool versions |

**Secrets**

Encrypted at rest inside inventory and variable files. The operator supplies
the decryption passphrase per invocation; no passphrase is stored in the
repository. Nothing sensitive is written to logs; test fixtures use obviously
fake values.

## 8. Contracts

Entry points are operator commands. Each declares required inputs, the state
it guarantees on success, and its failure boundary.

### 8.1 Virtual-machine provisioning

- Input: development inventory, desired state (present or absent),
  operator SSH public key, virtualisation URI.
- Guarantee on success: every named domain exists and matches the
  specification.
- Failure boundary: the external role suppresses its own errors, so the
  caller must assert outcomes afterwards. Do not trust a green run.

### 8.2 Cluster provisioning

- Input: inventory with a non-empty control-plane group and host addresses,
  version pins optional.
- Guarantee on success: firewall policy present, file sharing present on the
  prime node, cluster software at the pinned version on all nodes, API
  answering.
- Ordering: prime control plane before additional control planes and agents.
  The install step is guarded by a version marker so repeat runs are
  no-ops.
- Failure boundary: unreachable host stops that host; a control plane that
  never becomes reachable aborts dependent installs.

### 8.3 Test harness

- Input: virtualisation URI (defaults to the local system instance),
  operator SSH public key and private key, pinned dependencies.
- Commands: build, provision, inspect a host, tear down, full cycle.
- Guarantee on success: full cycle leaves the virtualisation host with no
  leftover domains or volumes.
- Sequences are configurable per scenario; a full cycle must include build,
  provision, teardown even when individual commands are used alone.

### 8.4 Application delivery (parked internals)

- Input: environment label, control-plane target.
- Guarantee: overlay applied; staging files removed afterwards.
- Failure boundary: apply errors surface directly; the transport is
  stateless.

### 8.5 External roles

Pinned by version. Variable surfaces are treated as interfaces; a pin change
requires re-running the full test cycle. Repository code must not patch a
vendored role — report the defect upstream and keep a local workaround in
the harness until it is fixed.

### 8.6 Cluster credentials

- Input: ssh target, service-account name, optional namespace, token
  lifetime, and output file.
- Guarantee: create leaves a service account bound to a cluster role; token
  prints a kubeconfig whose certificate authority is read from the target
  itself; delete removes the binding and the service account, and is a no-op
  when neither exists.
- Failure boundary: every name, the namespace, the lifetime, and the ssh
  target are validated locally before any remote call, and an unreachable
  target is reported as an ssh failure rather than a missing identity.
- Revocation limit: issued tokens expire and cannot be withdrawn. Removing
  the binding strips permissions from an unexpired token; recreating a
  binding that names the same service account restores them, because
  authorization matches subjects by name, not by uid.

## 9. Error handling and testing

- Two rules govern every task, from ADR 0001: keep code plain, and fail
  fast. Blanket error suppression is prohibited; tolerance is scoped to the
  single task where "already absent" is genuinely acceptable.
- Outcomes of third-party automation are always asserted afterwards.
- Gates, cheapest first: syntax and style linting of all declarative files
  and playbooks, then the full test cycle on real virtual machines.
- The main functional test is that the real cluster provisioning playbook
  runs clean, and that a second run reports no changes.
- Manual inspection (cluster health, service reachability) supplements the
  automated cycle; it is not a substitute for it.

## 10. External dependencies

### 10.1 Controller to hypervisor path

The operator's shell may run in a container on a machine that is not the
hypervisor. The two are joined by a single environment variable holding a
connection URI, and there is no default for it: the automation entry points
that create or destroy virtual machines abort when it is unset, rather than
assuming a local hypervisor that may be the wrong one or none at all.

Two consequences follow, and every tool and document must respect them:

- Only commands that accept the connection URI observe the hypervisor.
  Commands that report addresses, sockets, services, or files observe the
  controller. Reading the two as one system produces false conclusions.
- The development guests reach the LAN through source network address
  translation, so anything they log or filter on shows the bridge gateway
  address as the controller's source, never the controller's own address.
  Access rules written against the controller's LAN address do not match.

### 10.2 Dependency table

| Dependency | Used by | Failure behaviour |
|---|---|---|
| Virtualisation daemon (remote or local) | VM lifecycle | Commands fail with a connection error; harness must not report success |
| Virtualisation client tools and installer | VM lifecycle | Missing tool aborts before any change |
| Language bindings from the system interpreter | Virtualisation modules | Missing bindings fail module import; the runtime environment must expose system packages |
| Image-building tool on the controller | Cloud-init seed | Seed creation fails, surfaced by the post-create assertion |
| Host bridge network | VM networking | Installer aborts; the harness does not manage host networking |
| Operator SSH key pair | VM access, harness login | Missing key aborts provisioning |
| Distribution image and package archives | Provisioning | Download failure aborts the affected task |
| Release archives for cluster and tools | Version pins | Pin must exist upstream or install fails |
| Backup target | Backup role | Failure surfaces as backup failure; no local queueing |
| Wildcard DNS resolution | Development service URLs | Router DNS-rebind protection blocks it; documented caveat |

## 11. Non-functional rules

- Secrets: encrypted at rest, environment or prompt supplied, never logged.
- Credentials: a minted kubeconfig is written mode 0600 and expires by
  default; the repository holds no long-lived token.
- Bounded state: no caches or growing collections; the only bookkeeping is
  ephemeral and disposable.
- Isolation: dependencies live inside the checkout; nothing installs into the
  user home, because a home-directory copy silently shadows repository code.
- Resources: temporary files and staging archives are removed in the same
  run that creates them.
- Versioning: one version number for the whole repository, recorded with a
  changelog entry per release.

## 12. Change guide

- Add a managed host: extend the inventory, add its group memberships, then
  run the relevant domain playbook limited to that host.
- Add or change a virtual machine: edit the development inventory machine
  list only, then run the harness build step.
- Add a service or version pin: change group variables, not playbooks.
- Add a new concern: create a top-level playbook that targets its own group;
  do not extend an unrelated playbook.
- Replace or bump an external role: run the full test cycle, then update the
  upstream defect report if the reason was an upstream gap.
