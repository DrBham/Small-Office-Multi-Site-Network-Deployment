# Troubleshooting Cases

Three faults were injected into the working network, one at a time, on the ISP router. Each was diagnosed from RouterOS output and fixed, then the fix was confirmed with ping tests in both directions.

These cases were recorded on the first build, before the firewall was rebuilt with interface and address lists. Rule names and numbers in the reports match the case `.rsc` files and the Git tag [`v1.0`](https://github.com/DrBham/Small-Office-Multi-Site-Network-Deployment/tree/v1.0), not the current files in `configurations/`.

| # | Case | Fault | How it was found | Result |
|:-:|---|---|---|---|
| 01 | [WAN Link Failure](scenario-01-wan-link-failure/) | ISP `ether2` disabled | Interface `X`, route to HQ inactive | ICMP 5/5 both ways |
| 02 | [Firewall Policy Failure](scenario-02-firewall-policy-failure/) | ICMP DROP placed above FORWARD accepts | Rule order and counter (10 packets) | ICMP 5/5 both ways |
| 03 | [Static Route Failure](scenario-03-static-route-failure/) | Route to HQ via wrong next hop `10.255.10.9` | Interfaces up, route inactive, no `immediate-gw` | ICMP 5/5 both ways |

## Method

```mermaid
flowchart LR
    A[Working baseline] --> B[Inject fault] --> C[Observe symptoms] --> D[Diagnose] --> E[Fix] --> F[Retest]
```

Each case folder has:

- a report (`README.md`) with commands, findings, and root cause
- six screenshots: two failed pings, diagnosis, recovery, two successful pings
- two ISP configuration exports: before the fault and with the fault active

The three cases show how the symptoms differ for similar-looking outages:

| Symptom at the Branch client | Likely layer |
|---|---|
| *Destination network unreachable* from the ISP | Routing (Case 01, Case 03) |
| Silent timeout, links and routes healthy | Firewall (Case 02) |

---

[Project overview](../README.md)
