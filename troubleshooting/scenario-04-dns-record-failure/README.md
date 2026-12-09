# Case 04: DNS Record Failure

A wrong address in the HQ DNS record makes the intranet name unreachable from the Branch, while the web server itself stays healthy. Monitoring by IP keeps reporting `up`, so the fault is only visible once you compare the name with the address it returns.

| | |
|---|---|
| **Router** | `NDS-CHR-HQ` |
| **Fault** | Static DNS record `intranet.nds.lab` changed from `172.22.10.10` to `172.22.10.99` |
| **Root cause** | HQ answers DNS queries with an address where no server exists |
| **Fix** | Restore the record to `172.22.10.10` and flush the DNS cache |
| **Result** | Name resolves to `172.22.10.10` again, ICMP 5/5 |

Recorded in the lab on 2026-12-10 on the current build (PPPoE between ISP and Branch).

## Fault Injection

On HQ (also visible in [`CASE04-FAULT-INJECTION.rsc`](CASE04-FAULT-INJECTION.rsc), where this record is the only difference from the baseline):

```routeros
/ip dns static set [find name=intranet.nds.lab] address=172.22.10.99
/ip dns cache flush
```

## Symptoms

| Test | Result |
|---|---|
| `PC-BR-01` → `ping intranet.nds.lab` | Resolves to `172.22.10.99`, 5 timeouts |
| `PC-BR-01` → `ping 172.22.10.10` | 5/5 replies |

![Branch client resolves the intranet name to 172.22.10.99 and gets five timeouts](01-pc-br-name-failed.png)

![Branch client pings the web server IP 172.22.10.10 with five replies](02-pc-br-ip-ok.png)

The name fails and the IP works, so the network path and the server are fine. The problem is in the name lookup.

## Diagnosis

1. **The server is healthy.** Netwatch on the Branch probes the web server by IP (TCP port 80) and reports `up`.

   ```routeros
   /tool netwatch print
   ```

   ![Branch Netwatch shows NDS-MON-01 up for 172.22.10.10 port 80](03-branch-netwatch-up.png)

2. **DNS queries reach HQ.** Torch on the HQ WAN interface shows a query from `172.22.20.29` to `172.22.10.1` port 53 while the client pings the name again.

   ```routeros
   /tool torch interface=ether2 port=53 src-address=172.22.20.0/27
   ```

   ![HQ Torch shows a DNS query from the Branch client to 172.22.10.1 port 53](04-hq-torch-dns-query.png)

3. **HQ gives the wrong answer.** The static record points to `172.22.10.99`.

   ```routeros
   /ip dns static print where name=intranet.nds.lab
   ```

   ![HQ static DNS record for intranet.nds.lab set to 172.22.10.99](05-hq-dns-static-wrong.png)

## Fix and Validation

```routeros
/ip dns static set [find name=intranet.nds.lab] address=172.22.10.10
/ip dns cache flush
```

| Check | During fault | After fix |
|---|---|---|
| HQ record `intranet.nds.lab` | `172.22.10.99` | `172.22.10.10` |
| `ping intranet.nds.lab` from `PC-BR-01` | 0/5 | 5/5 |
| `ping 172.22.10.10` from `PC-BR-01` | 5/5 | 5/5 |

![HQ static DNS record restored to 172.22.10.10](06-hq-dns-static-fixed.png)

![Branch client resolves the intranet name to 172.22.10.10 with five replies](07-pc-br-name-recovered.png)

## Key Takeaways

- If a name fails but its IP works, check DNS before touching routes or firewall rules.
- Monitoring by IP proves the server is up. It cannot catch a wrong DNS record.
- Torch shows whether queries reach the DNS server; the record itself shows what the server answers.
- Flush the DNS cache after changing a record, or clients can keep getting the old answer.

## Files

- [`CASE04-BASELINE.rsc`](CASE04-BASELINE.rsc): HQ configuration before the fault
- [`CASE04-FAULT-INJECTION.rsc`](CASE04-FAULT-INJECTION.rsc): HQ configuration with the wrong record

Both are full exports for reference, not scripts to import into a running router.

---

[Troubleshooting index](../README.md) · [Project overview](../../README.md)
