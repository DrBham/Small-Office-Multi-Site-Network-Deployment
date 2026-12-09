<div align="center">

# Small Office Multi-Site Network Deployment

**Two-site MikroTik network with static routing, a PPPoE WAN link, Internet access through NAT, a logged stateful firewall, central DNS, time sync, per-user QoS, and service monitoring — built and validated in GNS3**

![RouterOS](https://img.shields.io/badge/MikroTik-RouterOS%207.23.8-2563eb?style=flat-square)
![GNS3](https://img.shields.io/badge/GNS3-2.2.63-0f766e?style=flat-square)
![Status](https://img.shields.io/badge/Status-Completed-16a34a?style=flat-square)
![License](https://img.shields.io/badge/License-MIT-64748b?style=flat-square)

</div>

## Overview

This project designs, deploys, and validates the network for **PT Nusa Digital Solusi (NDS)**, a fictional company with a **Headquarters** (25 users) and a **Branch Office** (10 users). The two sites are connected through a simulated private ISP using three MikroTik CHR routers.

The lab demonstrates:

- **IP planning** — VLSM subnetting for two LANs, two /30 WAN links, and a separate management network
- **Routing** — static inter-site routing through ISP transit, plus a default route from each site to the ISP for Internet access
- **WAN access** — the Branch connects to the ISP over PPPoE with CHAP/MS-CHAPv2 login, as a provider access link would
- **Services** — DHCP at both sites, a centralized Nginx HTTP server at HQ, HQ as the DNS server for both sites (`intranet.nds.lab`), and NTP time sync from the ISP router, which itself syncs to a public NTP server
- **Security** — stateful INPUT/FORWARD firewalls built on interface lists and address lists, default-drop rules that write to the log, management access restricted to WinBox/SSH from the management subnet, DST-NAT for HQ HTTP, and masquerade to the Internet with a NAT exemption so traffic between sites keeps its real addresses
- **QoS** — a PCQ simple queue that splits the Branch bandwidth evenly per user
- **Operations** — a read-only `noc-readonly` user group, a daily automatic configuration export, and Netwatch monitoring of the HQ web server from the Branch
- **Troubleshooting** — five controlled fault scenarios (link, firewall, route, DNS, PPPoE login), each diagnosed and recovered with evidence

The router features map to the [MikroTik MTCNA](https://mikrotik.com/training) course topics practiced in the companion [MTCNA home labs](https://github.com/DrBham/Mikrotik-HomeLabs-MTCNA) repository.

## Topology

![Network topology](assets/network-topology.png)

| Segment | Subnet | Gateway / Addresses |
|---|---|---|
| HQ LAN | `172.22.10.0/26` | GW `.1` · DHCP `.20–.59` · Nginx `172.22.10.10` |
| Branch LAN | `172.22.20.0/27` | GW `.1` · DHCP `.10–.29` |
| HQ ↔ ISP | `10.255.10.0/30` | HQ `.1` · ISP `.2` |
| ISP ↔ Branch (PPPoE) | `10.255.10.4/30` plan | ISP `.5` · Branch `.6`, assigned by the PPPoE session |
| Management (`ether1`) | `192.168.56.0/24` | VirtualBox Host-Only, DHCP |
| Internet uplink (ISP `ether4`) | DHCP from the GNS3 NAT node | `192.168.42.0/24` in the original lab |

| Router | Destination | Next hop |
|---|---|---|
| HQ | `0.0.0.0/0` (Internet) | `10.255.10.2` |
| HQ | `172.22.20.0/27` | `10.255.10.2` |
| ISP | `172.22.10.0/26` | `10.255.10.1` |
| ISP | `172.22.20.0/27` | `10.255.10.6` |
| ISP | `0.0.0.0/0` (Internet) | Learned by DHCP from the GNS3 NAT node |
| Branch | `172.22.10.0/26` | `10.255.10.5` |
| Branch | `0.0.0.0/0` (Internet) | `10.255.10.5` |

The ISP router models a **provider-managed WAN**: it runs a PPPoE server that logs in the Branch and hands it `10.255.10.6`, routes between the two sites, enforces the inter-site forwarding policy (ICMP, DNS, and HTTP only), and gives both sites Internet access through its own uplink. Each site masquerades its LAN to the Internet; the ISP masquerades again toward the GNS3 NAT node.

**Stack:** GNS3 2.2.63 + GNS3 VM with a NAT node for Internet, Oracle VirtualBox, MikroTik CHR, VPCS (4 clients), Docker `nginx:alpine`, WinBox / CLI / SSH.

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

### Internet Access and QoS

The third build connected the ISP to the Internet and added QoS at the Branch. Results were recorded in the lab on 2026-12-09.

| Feature | Test | Result |
|---|---|---|
| ISP uplink | `/ip dhcp-client print`, `/ip route print`, `/ping 1.1.1.1` on ISP | `ether4` bound by DHCP, one default route, 4/4 replies ([DHCP](assets/stage-2/01-isp-dhcp-uplink.png), [route](assets/stage-2/02-isp-default-route.png), [ping](assets/stage-2/03-isp-ping-internet.png)) |
| ISP time from the Internet | `/system ntp client print` on ISP | `synchronized` to `time.cloudflare.com`, stratum 3 ([screenshot](assets/stage-2/04-isp-ntp-synced.png)) |
| Only site routers reach the Internet through the ISP | `/ip firewall filter print detail` on ISP | `NDS-ISP-FWD-08` accepts `SITE-ROUTERS` from `CUSTOMER` to `UPLINK` ([rule](assets/stage-2/05-isp-fwd-internet-rule.png)) |
| HQ Internet access | Default route, NAT rules, `PC-HQ-01`: `ping 8.8.8.8` | Route `As` via `10.255.10.2`, 5/5 ([route](assets/stage-2/06-hq-routes.png), [NAT](assets/stage-2/07-hq-nat-rules.png), [ping](assets/stage-2/08-pc-hq-internet.png)) |
| NAT exemption between sites | `/ip firewall nat print stats` on HQ and Branch | Exemption and masquerade counters both increase, so site-to-site traffic is not translated ([HQ](assets/stage-2/09-hq-nat-stats.png), [Branch](assets/stage-2/15-branch-nat-stats.png)) |
| Branch Internet access | Default route, `PC-BR-01`: `ping 8.8.8.8` | Route `As` via `10.255.10.5`, 5/5 ([route](assets/stage-2/10-branch-routes.png), [ping](assets/stage-2/11-pc-br-internet.png)) |
| Earlier features still work | `ping intranet.nds.lab`, `ping 10.255.10.1`, Fetch, Netwatch from the Branch | 5/5, 5 timeouts (blocked), `code: 200`, `up` ([pings](assets/stage-2/12-pc-br-intranet-and-blocked.png), [Fetch](assets/stage-2/13-branch-fetch-dstnat.png), [Netwatch](assets/stage-2/14-branch-netwatch-up.png)) |
| PCQ at the Branch | Both Branch clients run `ping 8.8.8.8 -l 1400 -t`; `/queue simple print stats` | `pcq-queues=2/2`: each client gets its own sub-queue in both directions ([stats](assets/stage-2/16-branch-pcq-stats.png), [queue](assets/stage-2/17-winbox-simple-queue.png), [types](assets/stage-2/18-winbox-queue-types.png)) |

![Branch queue statistics showing two PCQ sub-queues in each direction](assets/stage-2/16-branch-pcq-stats.png)

### PPPoE WAN Link

The fourth build replaced the static ISP–Branch link with PPPoE. The addresses stay the same, so routes, address lists, and firewall rules did not change; only the interface-list members moved to the PPPoE interfaces. Neighbor discovery was also limited to the management list. Results were recorded in the lab on 2026-12-09 and 2026-12-10. MAC addresses are redacted in the screenshots.

| Feature | Test | Result |
|---|---|---|
| PPPoE server on the ISP | `/interface pppoe-server server print` | Service `NDS-WAN` on `ether3`, CHAP/MS-CHAPv2, one session per host, profile `PPP-BRANCH` ([server](assets/stage-3/01-isp-pppoe-server.png)) |
| Interface lists follow PPPoE | `/interface list member print` on ISP and Branch | ISP `SITE-BRANCH` and `CUSTOMER` = `pppoe-branch`; Branch `WAN` = `pppoe-out1` ([ISP](assets/stage-3/02-isp-list-members.png), [Branch](assets/stage-3/06-branch-list-members.png)) |
| Branch login | `/interface pppoe-client monitor pppoe-out1 once` | `connected`, MTU 1492, `10.255.10.6` from the session ([client](assets/stage-3/03-branch-pppoe-connected.png)) |
| ISP session | `/ppp active print`, `/interface print where name=pppoe-branch` | User `branch` with `10.255.10.6`, static interface `pppoe-branch` running ([session](assets/stage-3/05-isp-ppp-active.png)) |
| Routes unchanged | `/ip route print` on Branch | Default and HQ routes still `As` via `10.255.10.5`, now reached over `pppoe-out1` ([routes](assets/stage-3/04-branch-routes.png)) |
| Traffic over PPPoE | Client pings between sites, to `intranet.nds.lab`, to `10.255.10.1`, and to `8.8.8.8` | 5/5, 5/5, 5/5, 5 timeouts (blocked on purpose), 5/5 ([HQ→Branch](assets/stage-3/07-ping-hq-to-branch.png), [Branch→HQ](assets/stage-3/08-ping-branch-to-hq.png), [name](assets/stage-3/09-pc-br-intranet.png), [blocked](assets/stage-3/10-pc-br-wan-blocked.png), [Internet](assets/stage-3/11-pc-br-internet.png)) |
| Services from the Branch router | Fetch through DST-NAT, Netwatch, NTP | `code: 200`, `up`, `synchronized` to `10.255.10.5` ([Fetch](assets/stage-3/12-branch-fetch-dstnat.png), [Netwatch](assets/stage-3/13-branch-netwatch-up.png), [NTP](assets/stage-3/15-branch-ntp-synced.png)) |
| Site clocks after the change | `/system ntp client print` on HQ and ISP | HQ `synchronized` to `10.255.10.2`, stratum 6; the ISP serves its own clock (`using-local-clock`, stratum 5) ([HQ](assets/stage-3/16-hq-ntp-synced.png), [ISP](assets/stage-3/17-isp-ntp-local-clock.png)) |
| ISP firewall sees the new interface | `/ip firewall filter print stats where chain=forward` | Inter-site rules count Branch traffic (`FWD-03` 12 and `FWD-04` 15 packets) ([stats](assets/stage-3/14-isp-forward-stats.png)) |

![Branch PPPoE client connected to the ISP with MTU 1492 and address 10.255.10.6](assets/stage-3/03-branch-pppoe-connected.png)

**Terms:** an *interface list* groups ports by role (for example `WAN`), and an *address list* groups subnets by name, so rules stay readable when a port or subnet changes. *NTP* keeps router clocks in sync so logs from different routers line up. *Netwatch* is a RouterOS tool that probes a host and runs a script when its state changes. *Masquerade* rewrites private source addresses to the router's outgoing address so clients can reach the Internet; a *NAT exemption* is an accept rule placed before it that skips translation for traffic between sites. *PCQ* (Per Connection Queue) creates one sub-queue per client address, so each user gets an equal share of the limit. *PPPoE* (Point-to-Point Protocol over Ethernet) makes the customer router log in with a username and password before the provider gives it an address, as many DSL and fiber services do.

### Verify It Yourself

Run these on a lab built with the [final configurations](configurations/). Test clients in the original lab were `PC-HQ-01` (`172.22.10.59`) and `PC-BR-01` (`172.22.20.29`).

| Where | Command | Expected result |
|---|---|---|
| Any VPCS | `ip dhcp` | Address from the site's DHCP pool, gateway `.1` |
| `PC-HQ-01` | `ping 172.22.20.29` | 5 replies |
| `PC-BR-01` | `ping 172.22.10.59` | 5 replies |
| Each router | `/ip route print` | Static routes from the table above flagged `As` (active static); the ISP default route is `DAd` (from DHCP) |
| Branch router | `/tool fetch url="http://10.255.10.1/" src-address=172.22.20.1 output=none` | `status: finished` (served by HQ Nginx through DST-NAT) |
| HQ router | `/ip firewall nat print stats` | `NDS-NAT-01` packet counter increases |
| Each router | `/ip firewall filter print stats` | Rules end with an INPUT and a FORWARD default drop |
| `PC-BR-01` | `ip dhcp`, then `ping intranet.nds.lab` | DNS `172.22.10.1`; name resolves to `172.22.10.10`, 5 replies |
| `PC-BR-01` | `ping 10.255.10.1` | 5 timeouts (blocked on purpose) |
| Branch router | `/log print where message~"NDS-DROP-FWD"` | One drop entry per blocked ping |
| HQ and Branch routers | `/system ntp client print` | `status: synchronized` |
| Branch router | `/tool netwatch print` | `NDS-MON-01` status `up` |
| `PC-HQ-01` and `PC-BR-01` | `ping 8.8.8.8` | 5 replies (needs a working GNS3 NAT node) |
| HQ and Branch routers | `/ip firewall nat print stats` | Exemption counter rises on site-to-site pings, masquerade counter on Internet pings |
| Branch router | `/queue simple print stats` while both Branch clients ping the Internet | `pcq-queues=2/2` |
| ISP router | `/ppp active print` | Session `branch` with address `10.255.10.6` |
| Branch router | `/interface pppoe-client monitor pppoe-out1 once` | `status: connected` |

## Troubleshooting Scenarios

Each case contains a report, `.rsc` exports of the faulty router, and screenshots covering failure, diagnosis, and recovery. Cases 01–03 were recorded on the first build, before the hardening changes; that configuration is kept under the Git tag [`v1.0`](https://github.com/DrBham/Small-Office-Multi-Site-Network-Deployment/tree/v1.0). Cases 04–05 were recorded on the current build.

| # | Scenario | Injected Fault | Outcome |
|:-:|---|---|---|
| 01 | [WAN Link Failure](troubleshooting/scenario-01-wan-link-failure/) | ISP `ether2` disabled | Link restored, ICMP 5/5 both ways |
| 02 | [Firewall Policy Failure](troubleshooting/scenario-02-firewall-policy-failure/) | DROP rule placed above FORWARD accepts | Rule removed, ICMP 5/5 both ways |
| 03 | [Static Route Failure](troubleshooting/scenario-03-static-route-failure/) | Wrong next-hop `10.255.10.9` on ISP | Next-hop corrected, ICMP 5/5 both ways |
| 04 | [DNS Record Failure](troubleshooting/scenario-04-dns-record-failure/) | HQ record `intranet.nds.lab` points to `172.22.10.99` | Record restored, name resolves to `172.22.10.10`, 5/5 |
| 05 | [PPPoE Authentication Failure](troubleshooting/scenario-05-pppoe-authentication-failure/) | Branch PPPoE password changed on the ISP | Password restored, session up, 5/5 to HQ and Internet |

## Repository Structure

```text
├── assets/             # Topology diagram, GNS3 project file, build screenshots (stage-1/ to stage-3/)
├── configurations/     # Final RouterOS exports (HQ, ISP, Branch)
├── troubleshooting/    # Five fault scenarios with evidence
├── INSTALLATION.md     # Lab setup and reproduction guide
└── LICENSE
```

## Getting Started

See **[INSTALLATION.md](INSTALLATION.md)** to rebuild the lab. The `.gns3` file contains the topology only; CHR images, VM disks, and licenses are not included. The `.rsc` files are full configuration exports, not incremental scripts for already configured routers.

## Scope

**Out of scope:** VPN, VLANs, wireless, dynamic routing (OSPF/BGP), high availability, and inter-site SRC-NAT. This is a virtual lab environment, not a production-ready deployment; credentials and binary backups are excluded.

**Limitations:**

- The PCQ test shows per-user sub-queues, but the 512 kbps limit was not reached: VPCS clients can only send pings, about 23 kbps in total during the test.
- MikroTik CHR without a paid license limits each interface to about 1 Mbps, which is why the queue limits are small.
- HQ and Branch take their time from the ISP router, which serves its own clock (`use-local-clock=yes`). In the final build the ISP's NTP client reported `using-local-clock` instead of following `time.cloudflare.com`, with an offset of about 6.3 seconds. The three routers agree with each other, so their logs line up, but they can be a few seconds off real time. With `use-local-clock=no`, the ISP synced to Cloudflare, but HQ and Branch stayed at `waiting`.
- RouterOS exports leave out the PPPoE password, so it has to be set again after importing the configurations (see [INSTALLATION.md](INSTALLATION.md)).

## License

Released under the [MIT License](LICENSE).
