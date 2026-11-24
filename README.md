<div align="center">

# Small Office Multi-Site Network Deployment

**Two-site MikroTik network with static routing, stateful firewall, and NAT — built and validated in GNS3**

![RouterOS](https://img.shields.io/badge/MikroTik-RouterOS%207.23.8-2563eb?style=flat-square)
![GNS3](https://img.shields.io/badge/GNS3-2.2.61-0f766e?style=flat-square)
![Status](https://img.shields.io/badge/Status-Completed-16a34a?style=flat-square)
![License](https://img.shields.io/badge/License-MIT-64748b?style=flat-square)

</div>

## Overview

This project designs, deploys, and validates the network for **PT Nusa Digital Solusi (NDS)**, a fictional company with a **Headquarters** (25 users) and a **Branch Office** (10 users). The two sites are connected through a simulated private ISP using three MikroTik CHR routers.

The lab demonstrates:

- **IP planning** — VLSM subnetting for two LANs, two /30 WAN links, and a separate management network
- **Routing** — static inter-site routing through ISP transit
- **Services** — DHCP at both sites and a centralized Nginx HTTP server at HQ
- **Security** — stateful INPUT/FORWARD firewalls with default-drop, management access restricted to WinBox/SSH from the management subnet, and DST-NAT for HQ HTTP
- **Troubleshooting** — three controlled fault scenarios, each diagnosed and recovered with evidence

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

**Stack:** GNS3 2.2.61 + GNS3 VM, Oracle VirtualBox, MikroTik CHR, VPCS (4 clients), Docker `nginx:alpine`, WinBox / CLI / SSH.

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

## Troubleshooting Scenarios

Each case contains a report, baseline and fault-state `.rsc` exports, and six screenshots covering failure, diagnosis, and recovery.

| # | Scenario | Injected Fault | Outcome |
|:-:|---|---|---|
| 01 | [WAN Link Failure](troubleshooting/scenario-01-wan-link-failure/) | ISP `ether2` disabled | Link restored, ICMP 5/5 both ways |
| 02 | [Firewall Policy Failure](troubleshooting/scenario-02-firewall-policy-failure/) | DROP rule placed above FORWARD accepts | Rule removed, ICMP 5/5 both ways |
| 03 | [Static Route Failure](troubleshooting/scenario-03-static-route-failure/) | Wrong next-hop `10.255.10.9` on ISP | Next-hop corrected, ICMP 5/5 both ways |

## Repository Structure

```text
├── assets/             # Topology diagram and GNS3 project file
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
