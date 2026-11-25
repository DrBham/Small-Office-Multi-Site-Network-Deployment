# Case 02: Firewall Policy Failure

A misplaced DROP rule on the ISP router blocks ICMP between the sites. All links and routes stay healthy, so the fault only shows up in the firewall rule order and counters.

| | |
|---|---|
| **Router** | `NDS-CHR-ISP` |
| **Fault** | ICMP DROP rule (HQ LAN → Branch LAN) inserted at position 0 of the FORWARD chain |
| **Root cause** | The DROP rule is evaluated before the accept rules, including `accept established,related` |
| **Fix** | Remove the injected rule |
| **Result** | ICMP 5/5 in each direction after recovery |

## Fault Injection

The following rule was placed above the seven baseline FORWARD rules (shown as it appears in [`CASE02-FAULT-INJECTION.rsc`](CASE02-FAULT-INJECTION.rsc)):

```routeros
chain=forward action=drop protocol=icmp \
    src-address=172.22.10.0/26 dst-address=172.22.20.0/27 \
    comment="CASE02-FAULT-DROP-ICMP"
```

## Symptoms

| Test | Result |
|---|---|
| `PC-HQ-01` → `ping 172.22.20.29` | 5 timeouts |
| `PC-BR-01` → `ping 172.22.10.59` | 5 timeouts |

![HQ to Branch ping: five timeouts](01-ping-hq-to-branch-failed.png)

![Branch to HQ ping: five timeouts](02-ping-branch-to-hq-result.png)

Unlike Case 01, there is no ICMP error, only silence. That points to a filter, not a missing route.

## Diagnosis

```routeros
/ip firewall filter print stats where comment="CASE02-FAULT-DROP-ICMP"
/ip firewall filter print where chain=forward
```

The fault rule had matched **10 packets / 840 bytes** and sat at position 0, ahead of `NDS-ISP-FWD-01` (established/related) and the ICMP accept rules.

![Fault rule with 10 matched packets at the top of the FORWARD chain](03-isp-firewall-rule-investigation.png)

**Why both directions fail:** the rule only matches traffic from HQ to Branch. For HQ → Branch, the echo request is dropped. For Branch → HQ, the request gets through, but the echo reply travels HQ → Branch and is dropped by the same rule. The rule sits above `accept established,related`, so the reply is never accepted early. The 10 matched packets are consistent with 5 dropped requests plus 5 dropped replies.

## Fix and Validation

```routeros
/ip firewall filter remove [find where comment="CASE02-FAULT-DROP-ICMP"]
```

The baseline rules were left in their original order.

| Check | During fault | After fix |
|---|---|---|
| ISP FORWARD chain | Fault DROP at position 0 | 7 baseline rules |
| HQ → Branch ICMP | 0/5 | 5/5 |
| Branch → HQ ICMP | 0/5 | 5/5 |

![FORWARD chain back to the seven baseline rules](04-isp-firewall-rule-recovered.png)

![HQ to Branch ping: five replies](05-ping-hq-to-branch-recovered.png)

![Branch to HQ ping: five replies](06-ping-branch-to-hq-recovered.png)

## Key Takeaways

- RouterOS evaluates filter rules top-down. An early DROP overrides every later ACCEPT.
- A one-direction rule can break ping both ways, because requests and replies travel opposite directions.
- Rule counters (`print stats`) confirm which rule is dropping traffic. A timeout alone does not.

## Files

- [`CASE02-BASELINE.rsc`](CASE02-BASELINE.rsc): ISP configuration before the fault
- [`CASE02-FAULT-INJECTION.rsc`](CASE02-FAULT-INJECTION.rsc): ISP configuration with the fault rule present

Both are full exports for reference, not scripts to import into a running router.

---

[Troubleshooting index](../README.md) · [Project overview](../../README.md)
