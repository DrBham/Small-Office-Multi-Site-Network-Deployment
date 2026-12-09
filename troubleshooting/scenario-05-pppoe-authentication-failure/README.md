# Case 05: PPPoE Authentication Failure

The Branch WAN account password on the ISP no longer matches the password stored on the Branch router. The PPPoE session drops and cannot come back, so the Branch loses both the HQ link and the Internet.

| | |
|---|---|
| **Router** | `NDS-CHR-ISP` (fault), `NDS-CHR-BRANCH` (symptoms) |
| **Fault** | PPP secret `branch` given a different password, active session removed |
| **Root cause** | The ISP rejects the Branch login: `user branch authentication failed` |
| **Fix** | Restore the original password on the ISP secret |
| **Result** | Session up again with `10.255.10.6`, ICMP 5/5 to HQ and the Internet |

Recorded in the lab on 2026-12-10 on the current build. MAC addresses are redacted in the screenshots.

## Fault Injection

On the ISP:

```routeros
/ppp secret set [find name=branch] password=<WRONG-PASSWORD>
/ppp active remove [find name=branch]
```

There is no fault-state export for this case. RouterOS exports leave out PPP secret passwords, so the fault-state file would be identical to [`CASE05-BASELINE.rsc`](CASE05-BASELINE.rsc). The evidence is in the logs and the session tables below.

## Symptoms

| Test | Result |
|---|---|
| `PC-BR-01` → `ping 172.22.10.59` | 5 × *Destination network unreachable* from `172.22.20.1` |
| `PC-BR-01` → `ping 8.8.8.8` | 5 × *Destination network unreachable* from `172.22.20.1` |
| Branch Netwatch log | `HQ web DOWN` at 00:24:50 |

![Branch client ping to HQ returns network unreachable from the Branch gateway](01-pc-br-hq-unreachable.png)

![Branch client ping to 8.8.8.8 returns network unreachable from the Branch gateway](02-pc-br-internet-unreachable.png)

![Branch log shows NDS-NETWATCH HQ web DOWN](03-branch-netwatch-down.png)

The unreachable message comes from the Branch router itself. Its routes to HQ and the Internet use `10.255.10.5` as next hop, which only exists while the PPPoE session is up. With the session down, both routes go inactive.

## Diagnosis

1. **Branch: the PPPoE client cannot log in.**

   ```routeros
   /interface pppoe-client monitor pppoe-out1 once
   ```

   ![PPPoE client status: terminating, failed to authenticate ourselves to peer](04-branch-pppoe-auth-failed.png)

2. **Branch: the PPP log shows the same loop.** The session was connected, then from 00:24:48 every attempt ends with `failed to authenticate ourselves to peer`.

   ```routeros
   /log print where topics~"ppp"
   ```

   ![Branch PPP log: disconnect, then repeated authentication failures](05-branch-ppp-log.png)

3. **ISP: the server rejects the account.** The log shows the secret change, the session logout, and `user branch authentication failed` about every 10 seconds.

   ```routeros
   /log print where message~"branch"
   ```

   ![ISP log: secret changed, then repeated user branch authentication failed, then login after the fix](06-isp-auth-failed-log.png)

The Branch still finds the PPPoE server (discovery works, the server answers), so the cable and the server are fine. Only the login fails, which points to the credentials.

## Fix and Validation

On the ISP, set the secret back to the password the Branch uses:

```routeros
/ppp secret set [find name=branch] password=<PASSWORD-PPPOE>
```

The Branch retries on its own and logged in again 12 seconds after the fix (secret restored at 00:27:45, login at 00:27:57 in the ISP log).

| Check | During fault | After fix |
|---|---|---|
| ISP `/ppp active print` | No `branch` session | `branch`, `10.255.10.6` |
| Branch `pppoe-out1` | `failed to authenticate ourselves to peer` | `connected`, MTU 1492 |
| Branch Netwatch | `DOWN` | `UP` at 00:28:10 |
| `PC-BR-01` → HQ and `8.8.8.8` | Network unreachable | 5/5 each |

![ISP shows the branch PPPoE session active with 10.255.10.6](07-isp-ppp-active-recovered.png)

![Branch PPPoE client connected again, Netwatch log shows HQ web UP](08-branch-pppoe-recovered.png)

![Branch client pings HQ and 8.8.8.8 with five replies each](09-pc-br-recovered.png)

## Key Takeaways

- A PPPoE WAN is not up just because the cable is: check `/interface pppoe-client monitor` and `/ppp active`.
- *Destination network unreachable* from your own gateway means its route lost its next hop. Check why the link that provides that next hop went down.
- Read both sides: the client says it failed to authenticate, the server says which account failed.
- Keep passwords out of screenshots and exports. RouterOS exports already omit them.

## Files

- [`CASE05-BASELINE.rsc`](CASE05-BASELINE.rsc): ISP configuration before the fault (the secret password is not included)

---

[Troubleshooting index](../README.md) · [Project overview](../../README.md)
