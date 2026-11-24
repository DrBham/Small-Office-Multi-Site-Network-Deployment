# Case 01: WAN Link Failure

The ISP router's HQ-facing interface goes down. The static route toward the HQ LAN becomes inactive and the two sites lose contact in both directions.

| | |
|---|---|
| **Router** | `NDS-CHR-ISP` |
| **Fault** | `ether2` (toward HQ, `10.255.10.2/30`) administratively disabled |
| **Root cause** | Next hop `10.255.10.1` unreachable, so the route to `172.22.10.0/26` turned inactive |
| **Fix** | Re-enable `ether2` |
| **Result** | ICMP 5/5 in each direction after recovery |

```mermaid
flowchart LR
    HQ["HQ LAN<br/>172.22.10.0/26"] --- RHQ["NDS-CHR-HQ<br/>10.255.10.1"]
    RHQ -. "link down" .- ISP["NDS-CHR-ISP<br/>ether2 disabled"]
    ISP --- BR["NDS-CHR-BRANCH<br/>10.255.10.6"]
    BR --- LAN["Branch LAN<br/>172.22.20.0/27"]
```

## Fault Injection

```routeros
/interface ethernet disable [find where name="ether2"]
```

Only `ether2` was changed. The ISP–Branch link and the management interface `ether1` stayed up. There is no alternate path between the sites.

## Symptoms

| Test | Result |
|---|---|
| `PC-HQ-01` → `ping 172.22.20.29` | 5 timeouts |
| `PC-BR-01` → `ping 172.22.10.59` | 5 × *Destination network unreachable* from `10.255.10.5` (ISP) |

![HQ to Branch ping: five timeouts](01-ping-hq-to-branch-failed.png)

![Branch to HQ ping: network unreachable replies from the ISP](02-ping-branch-to-hq-failed.png)

The Branch side gets an explicit ICMP error, which points to a routing problem at the ISP rather than a lost packet.

## Diagnosis

```routeros
/interface ethernet print detail where name="ether2"
/ip route print detail where dst-address="172.22.10.0/26"
```

| Check | Observed |
|---|---|
| ISP `ether2` | `X` (disabled) |
| Route `172.22.10.0/26` | `Is` (inactive static), gateway `10.255.10.1`, `immediate-gw` empty |

![ISP interface disabled and HQ route inactive](03-isp-interface-and-route-investigation.png)

The route itself was intact. It went inactive only because its next hop could no longer be resolved.

## Fix and Validation

```routeros
/interface ethernet enable [find where name="ether2"]
```

| Check | Before | After |
|---|---|---|
| ISP `ether2` | `X` (disabled) | `R` (running) |
| Route to HQ LAN | `Is` (inactive) | `As` (active) |
| HQ → Branch ICMP | 0/5 | 5/5 |
| Branch → HQ ICMP | 0/5 | 5/5 |

![ISP interface running and HQ route active again](04-isp-interface-and-route-recovered.png)

![HQ to Branch ping: five replies](05-ping-hq-to-branch-recovered.png)

![Branch to HQ ping: five replies](06-ping-branch-to-hq-recovered.png)

HTTP was not retested in this case.

## Key Takeaways

- A static route depends on its next hop. When the link to the next hop fails, the route stays configured but stops forwarding.
- "Destination network unreachable" from a transit router points to that router's routing table.
- With static routing and a single path, one link failure isolates the sites. Redundancy would need a second path or dynamic routing.

## Files

- [`CASE01-BASELINE.rsc`](CASE01-BASELINE.rsc): ISP configuration before the fault
- [`CASE01-FAULT-INJECTION.rsc`](CASE01-FAULT-INJECTION.rsc): ISP configuration with the fault active

Both are full exports for reference, not scripts to import into a running router.

---

[Troubleshooting index](../README.md) · [Project overview](../../README.md)
