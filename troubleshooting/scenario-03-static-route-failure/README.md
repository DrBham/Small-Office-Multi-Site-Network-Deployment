# Case 03: Static Route Failure

The ISP router's route to the HQ LAN points to a wrong next hop. Every interface stays up, but the route goes inactive and the sites lose contact in both directions.

| | |
|---|---|
| **Router** | `NDS-CHR-ISP` |
| **Fault** | Route `172.22.10.0/26` gateway changed from `10.255.10.1` to `10.255.10.9` |
| **Root cause** | `10.255.10.9` is not on any connected subnet, so the route cannot resolve and stays inactive |
| **Fix** | Restore gateway `10.255.10.1` |
| **Result** | ICMP 5/5 in each direction after recovery |

## Fault Injection

```routeros
/ip route set [find where dst-address="172.22.10.0/26" and static] gateway=10.255.10.9
```

## Symptoms

| Test | Result |
|---|---|
| `PC-HQ-01` → `ping 172.22.20.29` | 5 timeouts |
| `PC-BR-01` → `ping 172.22.10.59` | 2 × *Destination network unreachable* from `10.255.10.5`, then 3 timeouts |

![HQ to Branch ping: five timeouts](01-ping-hq-to-branch-failed.png)

![Branch to HQ ping: unreachable replies from the ISP, then timeouts](02-ping-branch-to-hq-failed.png)

## Diagnosis

```routeros
/interface ethernet print where name="ether2"
/interface ethernet print where name="ether3"
/ip route print detail where dst-address="172.22.10.0/26"
```

| Check | Observed |
|---|---|
| ISP `ether2`, `ether3` | `R` (running) |
| Route `172.22.10.0/26` | `Is` (inactive static), gateway `10.255.10.9`, `immediate-gw` empty |

![Interfaces running but HQ route inactive with gateway 10.255.10.9](03-isp-static-route-investigation.png)

Healthy interfaces rule out a link failure (compare [Case 01](../scenario-01-wan-link-failure/)). The empty `immediate-gw` shows the next hop cannot be resolved.

**Why both directions fail:** Branch → HQ requests reach the ISP, which has no active route to the HQ LAN. HQ → Branch requests do reach the Branch, but the replies need the same missing ISP route to get back.

## Fix and Validation

```routeros
/ip route set [find where dst-address="172.22.10.0/26" and static] gateway=10.255.10.1
```

| Check | Before | After |
|---|---|---|
| Route to HQ LAN | `Is`, gateway `10.255.10.9` | `As`, `immediate-gw=10.255.10.1%ether2` |
| HQ → Branch ICMP | 0/5 | 5/5 |
| Branch → HQ ICMP | 0/5 | 5/5 |

![HQ route active again via 10.255.10.1 on ether2](04-isp-static-route-recovered.png)

![HQ to Branch ping: five replies](05-ping-hq-to-branch-recovered.png)

![Branch to HQ ping: five replies](06-ping-branch-to-hq-recovered.png)

## Key Takeaways

- A configured route is not necessarily an active route. Check the flags (`A` vs `I`) and `immediate-gw`.
- Running interfaces with an inactive route point to a next-hop problem, not a link problem.
- One-way routing faults often break traffic both ways because the return path is missing.

## Files

- [`CASE03-BASELINE.rsc`](CASE03-BASELINE.rsc): ISP configuration before the fault
- [`CASE03-FAULT-INJECTION.rsc`](CASE03-FAULT-INJECTION.rsc): ISP configuration with the wrong next hop

Both are full exports for reference, not scripts to import into a running router.

---

[Troubleshooting index](../README.md) · [Project overview](../../README.md)
