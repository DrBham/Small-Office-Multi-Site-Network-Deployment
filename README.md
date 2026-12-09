<div align="center">

# Small Office Multi-Site Network Deployment

**Two-site MikroTik network with static routing, a logged stateful firewall, NAT, central DNS, time sync, and service monitoring — built and validated in GNS3**

![RouterOS](https://img.shields.io/badge/MikroTik-RouterOS%207.23.8-2563eb?style=flat-square)
![GNS3](https://img.shields.io/badge/GNS3-2.2.63-0f766e?style=flat-square)
![Status](https://img.shields.io/badge/Status-Completed-16a34a?style=flat-square)
![License](https://img.shields.io/badge/License-MIT-64748b?style=flat-square)

</div>

## Overview

This project designs, deploys, and validates the network for **PT Nusa Digital Solusi (NDS)**, a fictional company with a **Headquarters** (25 users) and a **Branch Office** (10 users). The two sites are connected through a simulated private ISP using three MikroTik CHR routers.

The lab demonstrates:

- **IP planning** — VLSM subnetting for two LANs, two /30 WAN links, and a separate management network
- **Routing** — static inter-site routing through ISP transit
- **Services** — DHCP at both sites, a centralized Nginx HTTP server at HQ, HQ as the DNS server for both sites (`intranet.nds.lab`), and NTP time sync from the ISP router
- **Security** — stateful INPUT/FORWARD firewalls built on interface lists and address lists, default-drop rules that write to the log, management access restricted to WinBox/SSH from the management subnet, and DST-NAT for HQ HTTP
- **Operations** — a read-only `noc-readonly` user group, a daily automatic configuration export, and Netwatch monitoring of the HQ web server from the Branch
- **Troubleshooting** — three controlled fault scenarios, each diagnosed and recovered with evidence

The router features map to the [MikroTik MTCNA](https://mikrotik.com/training) course topics practiced in the companion [MTCNA home labs](https://github.com/DrBham/Mikrotik-HomeLabs-MTCNA) repository.

## Topology

![Network topology](assets/network-topology.png)

| Segment | Subnet | Gateway / Addresses |
|---|---|---|
| HQ LAN | `172.22.10.0/26` | GW `.1` · DHCP `.20–.59` · Nginx `172.22.10.10` |
| Branch LAN | `172.22.20.0/27` | GW `.1` · DHCP `.10–.29` |
| HQ ↔ ISP | `10.255.10.0/30` | HQ `.1` · ISP `.2` |
| ISP ↔ Branch | `10.255.10.4/30` | ISP `.5` · Branch `.6` |
| Management (`ether1`) | `192.168.56.0/24` | VirtualBox Host-Only, DHCP |

| Router | Destination | Next hop |
|---|---|---|
| HQ | `172.22.20.0/27` | `10.255.10.2` |
| ISP | `172.22.10.0/26` | `10.255.10.1` |
| ISP | `172.22.20.0/27` | `10.255.10.6` |
| Branch | `172.22.10.0/26` | `10.255.10.5` |
| Branch | `10.255.10.1/32` (HQ WAN, for DST-NAT HTTP) | `10.255.10.5` |

The ISP router models a **provider-managed private WAN**: it routes between the two sites and enforces the inter-site forwarding policy (ICMP and HTTP only). It does not provide Internet access.

**Stack:** GNS3 2.2.63 + GNS3 VM, Oracle VirtualBox, MikroTik CHR, VPCS (4 clients), Docker `nginx:alpine`, WinBox / CLI / SSH.

## Validation Results

| Test | Result |
|---|---|
| DHCP leases on VPCS clients | 4/4 received correct addressing |
| ICMP HQ ↔ Branch | 5/5 replies in each direction |
| HTTP to HQ Nginx (direct) | `200 OK` |
| HTTP via HQ WAN DST-NAT (`10.255.10.1:80` → `172.22.10.10:80`) | `200 OK`, NAT counter incremented |
| Firewall negative test (blocked forwarding) | 5/5 dropped, drop counter +5 |
| SSH management access | Verified on all three routers |

> HTTP tests were sourced from the Branch router (`172.22.20.1`) with RouterOS Fetch, not from a Branch LAN client.

### Hardening and Operations

The second build added these features on the same topology and addressing. Results were recorded in the lab on 2026-12-09; each row links to its screenshot.

| Feature | Test | Result |
|---|---|---|
| Interface lists and address lists | `/interface list member print`, `/ip firewall address-list print` on ISP | Roles `MGMT`, `SITE-HQ`, `SITE-BRANCH`, `CUSTOMER`; 8 address entries ([lists](assets/stage-1/01-isp-interface-lists.png), [addresses](assets/stage-1/02-isp-address-lists.png)) |
| Rebuilt firewall keeps service working | Ping both ways, Branch Fetch through DST-NAT | 5/5 each way, `code: 200` ([HQ→Branch](assets/stage-1/03-ping-hq-to-branch.png), [Branch→HQ](assets/stage-1/04-ping-branch-to-hq.png), [Fetch](assets/stage-1/05-branch-fetch-dstnat.png)) |
| Default drop is logged | `PC-BR-01` pings HQ WAN `10.255.10.1` (not allowed) | 5 timeouts, 5 `NDS-DROP-FWD` log entries ([ping](assets/stage-1/06-branch-blocked-ping.png), [log](assets/stage-1/07-branch-drop-log.png)) |
| Rule counters | `/ip firewall filter print stats` on HQ | Allow rules count traffic; the FORWARD default drop stays at 0 packets ([stats](assets/stage-1/16-hq-filter-stats.png)) |
| Central DNS | `PC-BR-01`: `ping intranet.nds.lab` | DNS `172.22.10.1` from DHCP, name resolves to `172.22.10.10`, 5/5 ([static entry](assets/stage-1/08-hq-dns-static.png), [client](assets/stage-1/09-pc-br-dns-resolve.png)) |
| NTP time sync | `/system ntp client print` on HQ and Branch | `synchronized` to the ISP router ([HQ](assets/stage-1/10-hq-ntp-synced.png), [Branch](assets/stage-1/11-branch-ntp-synced.png)) |
| Read-only NOC account | Log in to HQ as `noc` | Terminal refused: `not enough permissions` ([screenshot](assets/stage-1/12-hq-noc-readonly-denied.png)) |
| Daily export | `/system script run nds-export` | `auto-NDS-CHR-HQ.rsc` created ([file](assets/stage-1/13-hq-auto-export.png)) |
| Netwatch | Stop and restart the Nginx node | Status `up`, log `UP → DOWN → UP` ([status](assets/stage-1/14-branch-netwatch-up.png), [log](assets/stage-1/15-branch-netwatch-log.png)) |

![Branch firewall log showing five dropped pings to the HQ WAN address](assets/stage-1/07-branch-drop-log.png)

**Terms:** an *interface list* groups ports by role (for example `WAN`), and an *address list* groups subnets by name, so rules stay readable when a port or subnet changes. *NTP* keeps router clocks in sync so logs from different routers line up. *Netwatch* is a RouterOS tool that probes a host and runs a script when its state changes.

### Verify It Yourself

Run these on a lab built with the [final configurations](configurations/). Test clients in the original lab were `PC-HQ-01` (`172.22.10.59`) and `PC-BR-01` (`172.22.20.29`).

| Where | Command | Expected result |
|---|---|---|
| Any VPCS | `ip dhcp` | Address from the site's DHCP pool, gateway `.1` |
| `PC-HQ-01` | `ping 172.22.20.29` | 5 replies |
| `PC-BR-01` | `ping 172.22.10.59` | 5 replies |
| Each router | `/ip route print` | Static routes from the table above flagged `As` (active static) |
| Branch router | `/tool fetch url="http://10.255.10.1/" src-address=172.22.20.1 output=none` | `status: finished` (served by HQ Nginx through DST-NAT) |
| HQ router | `/ip firewall nat print stats` | `NDS-NAT-01` packet counter increases |
| Each router | `/ip firewall filter print stats` | Rules end with an INPUT and a FORWARD default drop |
| `PC-BR-01` | `ip dhcp`, then `ping intranet.nds.lab` | DNS `172.22.10.1`; name resolves to `172.22.10.10`, 5 replies |
| `PC-BR-01` | `ping 10.255.10.1` | 5 timeouts (blocked on purpose) |
| Branch router | `/log print where message~"NDS-DROP-FWD"` | One drop entry per blocked ping |
| HQ and Branch routers | `/system ntp client print` | `status: synchronized` |
| Branch router | `/tool netwatch print` | `NDS-MON-01` status `up` |

## Troubleshooting Scenarios

Each case contains a report, baseline and fault-state `.rsc` exports, and six screenshots covering failure, diagnosis, and recovery. The cases were recorded on the first build, before the hardening changes; that configuration is kept under the Git tag [`v1.0`](https://github.com/DrBham/Small-Office-Multi-Site-Network-Deployment/tree/v1.0).

| # | Scenario | Injected Fault | Outcome |
|:-:|---|---|---|
| 01 | [WAN Link Failure](troubleshooting/scenario-01-wan-link-failure/) | ISP `ether2` disabled | Link restored, ICMP 5/5 both ways |
| 02 | [Firewall Policy Failure](troubleshooting/scenario-02-firewall-policy-failure/) | DROP rule placed above FORWARD accepts | Rule removed, ICMP 5/5 both ways |
| 03 | [Static Route Failure](troubleshooting/scenario-03-static-route-failure/) | Wrong next-hop `10.255.10.9` on ISP | Next-hop corrected, ICMP 5/5 both ways |

## Repository Structure

```text
├── assets/             # Topology diagram, GNS3 project file, hardening screenshots (stage-1/)
├── configurations/     # Final RouterOS exports (HQ, ISP, Branch)
├── troubleshooting/    # Three fault scenarios with evidence
├── INSTALLATION.md     # Lab setup and reproduction guide
└── LICENSE
```

## Getting Started

See **[INSTALLATION.md](INSTALLATION.md)** to rebuild the lab. The `.gns3` file contains the topology only; CHR images, VM disks, and licenses are not included. The `.rsc` files are full configuration exports, not incremental scripts for already configured routers.

## Scope

**Out of scope:** public Internet access, VPN, VLANs, wireless, dynamic routing (OSPF/BGP), high availability, and inter-site SRC-NAT. This is a virtual lab environment, not a production-ready deployment; credentials and binary backups are excluded.

## License

Released under the [MIT License](LICENSE).
