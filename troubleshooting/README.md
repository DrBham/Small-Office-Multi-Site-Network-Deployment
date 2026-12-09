# Troubleshooting Cases

Five faults were injected into the working network, one at a time. Each was diagnosed from RouterOS output and fixed, then the fix was confirmed with tests from the clients.

Cases 01–03 were recorded on the first build, before the firewall was rebuilt with interface and address lists. Rule names and numbers in those reports match their `.rsc` files and the Git tag [`v1.0`](https://github.com/DrBham/Small-Office-Multi-Site-Network-Deployment/tree/v1.0), not the current files in `configurations/`. Cases 04–05 were recorded on the current build, with PPPoE between the ISP and the Branch.

| # | Case | Fault | How it was found | Result |
|:-:|---|---|---|---|
| 01 | [WAN Link Failure](scenario-01-wan-link-failure/) | ISP `ether2` disabled | Interface `X`, route to HQ inactive | ICMP 5/5 both ways |
| 02 | [Firewall Policy Failure](scenario-02-firewall-policy-failure/) | ICMP DROP placed above FORWARD accepts | Rule order and counter (10 packets) | ICMP 5/5 both ways |
| 03 | [Static Route Failure](scenario-03-static-route-failure/) | Route to HQ via wrong next hop `10.255.10.9` | Interfaces up, route inactive, no `immediate-gw` | ICMP 5/5 both ways |
| 04 | [DNS Record Failure](scenario-04-dns-record-failure/) | HQ record `intranet.nds.lab` → `172.22.10.99` | Name fails, IP works, Netwatch `up`, Torch, static record | Name resolves to `172.22.10.10`, 5/5 |
| 05 | [PPPoE Authentication Failure](scenario-05-pppoe-authentication-failure/) | Branch PPP secret password changed on the ISP | PPPoE monitor and logs on both routers | Session restored, 5/5 to HQ and Internet |

## Method

```mermaid
flowchart LR
    A[Working baseline] --> B[Inject fault] --> C[Observe symptoms] --> D[Diagnose] --> E[Fix] --> F[Retest]
```

Each case folder has:

- a report (`README.md`) with commands, findings, and root cause
- screenshots of the failure, the diagnosis, and the recovery
- configuration exports of the faulty router: before the fault and, where the export can show it, with the fault active (Case 05 has a baseline only, because exports leave out PPP passwords)

The cases show how the symptoms differ for similar-looking outages:

| Symptom at the Branch client | Likely layer |
|---|---|
| *Destination network unreachable* from the ISP | Routing (Case 01, Case 03) |
| Silent timeout, links and routes healthy | Firewall (Case 02) |
| Name fails, the same server's IP works | DNS (Case 04) |
| *Destination network unreachable* from the Branch's own gateway, PPPoE not `connected` | WAN access login (Case 05) |

---

[Project overview](../README.md)
