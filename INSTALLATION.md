# Lab Setup Guide

How to rebuild this lab on your own machine. The repository provides the topology and the final RouterOS configurations. It does **not** include VM disks, CHR images, or licenses, so this is a manual setup, not a one-click deployment.

[Project overview](README.md) · [Troubleshooting cases](troubleshooting/)

## Requirements

| Component | Version used in the original lab |
|---|---|
| GNS3 + GNS3 VM | 2.2.63 (GUI and VM versions must match) |
| Oracle VirtualBox | Host-Only network `192.168.56.0/24` |
| MikroTik CHR | RouterOS 7.23.8 (3 instances: HQ, ISP, Branch) |
| VPCS | 4 clients, built into GNS3 |
| Docker image | `nginx:alpine` (HQ web server) |
| GNS3 NAT node | Internet uplink for the ISP, runs on the GNS3 VM |
| Management tools | WinBox, SSH |

Download CHR images from MikroTik directly. They are not distributed here.

## 1. Prepare the Host

1. Install GNS3, VirtualBox, and the GNS3 VM, and connect GNS3 to the GNS3 VM.
2. Create three CHR virtual machines and add them to GNS3 as templates.
3. Create a VirtualBox Host-Only network `192.168.56.0/24` with DHCP enabled. Each router's `ether1` gets its management address here.
4. Keep the management network isolated from untrusted networks.

## 2. Build the Topology

1. Open [`assets/Small-Office-Multi-Site-Network-Deployment.gns3`](assets/Small-Office-Multi-Site-Network-Deployment.gns3) with **File → Open Project**.
2. If GNS3 reports missing templates, map them to your local CHR, VPCS, switch, and Docker templates. If the project will not open, rebuild it by hand from [`network-topology.png`](assets/network-topology.png).
3. Check the result: 3 routers, 2 switches, 4 VPCS, 1 Nginx server, 1 NAT node. The NAT node needs the GNS3 VM to have Internet access.
4. Check the cabling against this table before loading any configuration. The exports depend on it.

| Router | `ether1` | `ether2` | `ether3` | `ether4` |
|---|---|---|---|---|
| HQ | Management (DHCP) | `10.255.10.1/30` to ISP | `172.22.10.1/26` HQ LAN | Not used |
| ISP | Management (DHCP) | `10.255.10.2/30` to HQ | PPPoE server to Branch (`10.255.10.5`) | Internet, DHCP from the NAT node |
| Branch | Management (DHCP) | PPPoE client to ISP (`10.255.10.6`) | `172.22.20.1/27` Branch LAN | Not used |

## 3. Load the Router Configurations

Use fresh, unconfigured CHR instances only. Importing a full export into a router that already has configuration creates duplicates and can lock you out.

1. Upload the matching file from [`configurations/`](configurations/) to each router (for example with WinBox **Files**).
2. Test the file first:

   ```routeros
   /import file-name=NDS-CHR-HQ-FINAL.rsc verbose=yes dry-run
   ```

3. If the dry run shows no errors, import it without `dry-run`. A fresh CHR already runs a DHCP client on `ether1`; if the import reports it as a duplicate, remove the existing client first.
4. Repeat for `NDS-CHR-ISP-FINAL.rsc` and `NDS-CHR-BRANCH-FINAL.rsc`. Import the ISP first: HQ and Branch take their time from it over NTP.
5. Exports do not contain user accounts. Create the read-only NOC user on each router with your own password:

   ```routeros
   /user add name=noc group=noc-readonly password=<PASSWORD>
   ```

6. Exports also leave out the PPPoE password. Pick one password and set it on both ends, or the Branch WAN will not come up:

   ```routeros
   # ISP
   /ppp secret set [find name=branch] password=<PASSWORD-PPPOE>
   # Branch
   /interface pppoe-client set pppoe-out1 password=<PASSWORD-PPPOE>
   ```

   Check with `/ppp active print` on the ISP: the `branch` session should show `10.255.10.6`.

Keep GNS3 console access open while importing. If an interface mismatch blocks management access, you can still fix it from the console.

Do not import the files in `troubleshooting/`. They contain deliberate faults.

See [MikroTik Configuration Management](https://help.mikrotik.com/docs/spaces/ROS/pages/328155/Configuration%2BManagement) for import details.

## 4. Configure the Web Server and Clients

1. Give the Nginx container a static address: `172.22.10.10/26`, gateway `172.22.10.1`, port 80. RouterOS exports do not configure Docker.
2. On each VPCS, run `ip dhcp` to get an address from the site's pool.

## 5. Verify

Run the checks in [Verify It Yourself](README.md#verify-it-yourself). All of them should pass before you try the troubleshooting cases.

## If a Link Fails One Way

In the original lab, one link passed frames from HQ to the ISP but not back after a host restart: the ISP answered ARP, and HQ never received the reply. GNS3 builds each link from local UDP ports. Another program (here the NVIDIA container service, on `127.0.0.1:10010`) had taken a port in the GNS3 range, so Windows sent the link's traffic to that program.

To check, list the owners of the UDP ports GNS3 uses:

```powershell
Get-NetUDPEndpoint | Where-Object LocalPort -ge 10000 | Sort-Object LocalPort | Select-Object LocalAddress, LocalPort, @{n='Process';e={(Get-Process -Id $_.OwningProcess).ProcessName}}
```

If a process other than `ubridge` or `VirtualBoxVM` owns a port in the range, move the range in **Edit → Preferences → Server → UDP tunneling port range** (the lab used `30000`–`35000`), then quit GNS3 completely and open the project again.

## Limitations

- This setup was built and tested on one machine. A rebuild on other hardware has not been tested end to end.
- Management IPs, MAC addresses, and template names will differ on your machine.
- Stop all GNS3 nodes before you shut down or restart the host, and start them again afterwards. Links can stay broken if the host restarts with nodes running.
- The configurations are for a lab. Review them before using any part in production.
