# 2026-12-10 00:29:13 by RouterOS 7.23.8
#
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
set [ find default-name=ether5 ] disable-running-check=no
/interface pppoe-server
add comment="NDS static PPPoE interface for Branch" name=pppoe-branch \
    service=NDS-WAN user=branch
/interface list
add comment="NDS management (VirtualBox Host-Only)" name=MGMT
add comment="NDS link to HQ" name=SITE-HQ
add comment="NDS link to Branch" name=SITE-BRANCH
add comment="NDS all customer-facing links" name=CUSTOMER
add comment="NDS upstream to Internet (GNS3 NAT)" name=UPLINK
/ppp profile
add change-tcp-mss=yes comment="NDS Branch PPPoE" local-address=10.255.10.5 \
    name=PPP-BRANCH only-one=yes remote-address=10.255.10.6
/system script
add dont-require-permissions=no name=nds-export owner=admin policy=\
    ftp,read,write,policy,test source=\
    ":local n [/system identity get name]; /export file=(\"auto-\" . \$n)"
/user group
add comment="NDS NOC read-only" name=noc-readonly policy="local,ssh,read,test,\
    winbox,!telnet,!ftp,!reboot,!write,!policy,!password,!web,!sniff,!sensitiv\
    e,!api,!romon,!rest-api"
/ip neighbor discovery-settings
set discover-interface-list=MGMT
/interface list member
add interface=ether1 list=MGMT
add interface=ether2 list=SITE-HQ
add interface=ether2 list=CUSTOMER
add interface=ether4 list=UPLINK
add interface=pppoe-branch list=SITE-BRANCH
add interface=pppoe-branch list=CUSTOMER
/interface pppoe-server server
add authentication=chap,mschap2 default-profile=PPP-BRANCH disabled=no \
    interface=ether3 one-session-per-host=yes service-name=NDS-WAN
/ip address
add address=10.255.10.2/30 interface=ether2 network=10.255.10.0
/ip dhcp-client
add add-default-route=no interface=ether1 name=client1
add comment="NDS-ISP-UPLINK GNS3 NAT" interface=ether4 name=client2 \
    use-peer-ntp=no
/ip firewall address-list
add address=192.168.56.0/24 comment="Management network" list=MGMT-NET
add address=172.22.10.0/26 comment="HQ LAN" list=HQ-LAN
add address=172.22.20.0/27 comment="Branch LAN" list=BRANCH-LAN
add address=172.22.10.10 comment="HQ Nginx" list=SRV-WEB
add address=172.22.10.1 comment="HQ router DNS" list=HQ-DNS
add address=10.255.10.1 comment="HQ WAN DST-NAT HTTP" list=HQ-WAN-WEB
add address=10.255.10.1 comment="HQ WAN" list=SITE-ROUTERS
add address=10.255.10.6 comment="Branch WAN" list=SITE-ROUTERS
/ip firewall filter
add action=accept chain=input comment=\
    "NDS-ISP-INPUT-01 Allow Established Related" connection-state=\
    established,related,untracked
add action=drop chain=input comment="NDS-ISP-INPUT-02 Drop Invalid" \
    connection-state=invalid
add action=accept chain=input comment=\
    "NDS-ISP-INPUT-03 Allow WinBox SSH Management" dst-port=22,8291 \
    in-interface-list=MGMT protocol=tcp src-address-list=MGMT-NET
add action=accept chain=input comment=\
    "NDS-ISP-INPUT-04 Allow ICMP Site Routers" in-interface-list=CUSTOMER \
    protocol=icmp src-address-list=SITE-ROUTERS
add action=accept chain=input comment=\
    "NDS-ISP-INPUT-05 Allow NTP Site Routers" dst-port=123 in-interface-list=\
    CUSTOMER protocol=udp src-address-list=SITE-ROUTERS
add action=drop chain=input comment=\
    "NDS-ISP-INPUT-06 Drop Other Management No Log" in-interface-list=MGMT
add action=drop chain=input comment="NDS-ISP-INPUT-07 Default Drop" log=yes \
    log-prefix=NDS-DROP-IN
add action=accept chain=forward comment=\
    "NDS-ISP-FWD-01 Allow Established Related" connection-state=\
    established,related,untracked
add action=drop chain=forward comment="NDS-ISP-FWD-02 Drop Invalid" \
    connection-state=invalid
add action=accept chain=forward comment=\
    "NDS-ISP-FWD-03 Allow HQ to Branch ICMP" connection-state=new \
    dst-address-list=BRANCH-LAN in-interface-list=SITE-HQ out-interface-list=\
    SITE-BRANCH protocol=icmp src-address-list=HQ-LAN
add action=accept chain=forward comment=\
    "NDS-ISP-FWD-04 Allow Branch to HQ ICMP" connection-state=new \
    dst-address-list=HQ-LAN in-interface-list=SITE-BRANCH out-interface-list=\
    SITE-HQ protocol=icmp src-address-list=BRANCH-LAN
add action=accept chain=forward comment=\
    "NDS-ISP-FWD-05 Allow Branch DNS to HQ" connection-state=new \
    dst-address-list=HQ-DNS dst-port=53 in-interface-list=SITE-BRANCH \
    out-interface-list=SITE-HQ protocol=udp src-address-list=BRANCH-LAN
add action=accept chain=forward comment=\
    "NDS-ISP-FWD-06 Allow Branch Direct HTTP" connection-state=new \
    dst-address-list=SRV-WEB dst-port=80 in-interface-list=SITE-BRANCH \
    out-interface-list=SITE-HQ protocol=tcp src-address-list=BRANCH-LAN
add action=accept chain=forward comment=\
    "NDS-ISP-FWD-07 Allow Branch HQ WAN HTTP" connection-state=new \
    dst-address-list=HQ-WAN-WEB dst-port=80 in-interface-list=SITE-BRANCH \
    out-interface-list=SITE-HQ protocol=tcp src-address-list=BRANCH-LAN
add action=accept chain=forward comment=\
    "NDS-ISP-FWD-08 Allow Site Routers to Internet" connection-state=new \
    in-interface-list=CUSTOMER out-interface-list=UPLINK src-address-list=\
    SITE-ROUTERS
add action=drop chain=forward comment="NDS-ISP-FWD-09 Default Drop" log=yes \
    log-prefix=NDS-DROP-FWD
/ip firewall nat
add action=masquerade chain=srcnat comment=\
    "NDS-ISP-NAT-01 Masquerade to Internet" out-interface-list=UPLINK
/ip route
add disabled=no distance=1 dst-address=172.22.10.0/26 gateway=10.255.10.1 \
    routing-table=main
add disabled=no distance=1 dst-address=172.22.20.0/27 gateway=10.255.10.6 \
    routing-table=main
/ip service
set ftp disabled=yes
set ssh address=192.168.56.0/24
set telnet disabled=yes
set www disabled=yes
set reverse-proxy disabled=yes
set winbox address=192.168.56.0/24
set api disabled=yes
set api-ssl disabled=yes
/ppp secret
add comment="NDS Branch WAN account" name=branch profile=PPP-BRANCH service=\
    pppoe
/system clock
set time-zone-autodetect=no time-zone-name=Asia/Makassar
/system identity
set name=NDS-CHR-ISP
/system ntp client
set enabled=yes
/system ntp server
set enabled=yes use-local-clock=yes
/system ntp client servers
add address=time.cloudflare.com
/system scheduler
add interval=1d name=NDS-DAILY-EXPORT on-event=nds-export policy=\
    ftp,read,write,policy,test start-date=2026-12-09 start-time=02:00:00
