# 2026-12-09 21:22:21 by RouterOS 7.23.8
#
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
set [ find default-name=ether5 ] disable-running-check=no
/interface list
add comment="NDS management (VirtualBox Host-Only)" name=MGMT
add comment="NDS link to ISP" name=WAN
add comment="NDS site LAN" name=LAN
/ip pool
add name=POOL-BRANCH-LAN ranges=172.22.20.10-172.22.20.29
/ip dhcp-server
add address-pool=POOL-BRANCH-LAN interface=ether3 lease-time=1d name=\
    DHCP-BRANCH-LAN
/system script
add dont-require-permissions=no name=nds-export owner=admin policy=\
    ftp,read,write,policy,test source=\
    ":local n [/system identity get name]; /export file=(\"auto-\" . \$n)"
/user group
add comment="NDS NOC read-only" name=noc-readonly policy="local,ssh,read,test,\
    winbox,!telnet,!ftp,!reboot,!write,!policy,!password,!web,!sniff,!sensitiv\
    e,!api,!romon,!rest-api"
/interface list member
add interface=ether1 list=MGMT
add interface=ether2 list=WAN
add interface=ether3 list=LAN
/ip address
add address=10.255.10.6/30 interface=ether2 network=10.255.10.4
add address=172.22.20.1/27 interface=ether3 network=172.22.20.0
/ip dhcp-client
add interface=ether1 name=client1
/ip dhcp-server network
add address=172.22.20.0/27 dns-server=172.22.10.1 gateway=172.22.20.1
/ip firewall address-list
add address=192.168.56.0/24 comment="Management network" list=MGMT-NET
add address=172.22.10.0/26 comment="HQ LAN" list=HQ-LAN
add address=172.22.20.0/27 comment="Branch LAN" list=BRANCH-LAN
add address=172.22.10.10 comment="HQ Nginx" list=SRV-WEB
add address=172.22.10.1 comment="HQ router DNS" list=HQ-DNS
add address=10.255.10.1 comment="HQ WAN DST-NAT HTTP" list=HQ-WAN-WEB
/ip firewall filter
add action=accept chain=input comment=\
    "NDS-BR-INPUT-01 Allow Established Related" connection-state=\
    established,related,untracked
add action=drop chain=input comment="NDS-BR-INPUT-02 Drop Invalid" \
    connection-state=invalid
add action=accept chain=input comment=\
    "NDS-BR-INPUT-03 Allow WinBox SSH Management" dst-port=22,8291 \
    in-interface-list=MGMT protocol=tcp src-address-list=MGMT-NET
add action=accept chain=input comment="NDS-BR-INPUT-04 Allow DHCP Branch LAN" \
    dst-port=67 in-interface-list=LAN protocol=udp
add action=accept chain=input comment="NDS-BR-INPUT-05 Allow ICMP Branch LAN" \
    in-interface-list=LAN protocol=icmp src-address-list=BRANCH-LAN
add action=accept chain=input comment="NDS-BR-INPUT-06 Allow ICMP HQ LAN" \
    in-interface-list=WAN protocol=icmp src-address-list=HQ-LAN
add action=accept chain=input comment=\
    "NDS-BR-INPUT-07 Allow ICMP ISP Neighbor" in-interface-list=WAN protocol=\
    icmp src-address=10.255.10.5
add action=drop chain=input comment=\
    "NDS-BR-INPUT-08 Drop Other Management No Log" in-interface-list=MGMT
add action=drop chain=input comment="NDS-BR-INPUT-09 Default Drop" log=yes \
    log-prefix=NDS-DROP-IN
add action=accept chain=forward comment=\
    "NDS-BR-FWD-01 Allow Established Related" connection-state=\
    established,related,untracked
add action=drop chain=forward comment="NDS-BR-FWD-02 Drop Invalid" \
    connection-state=invalid
add action=accept chain=forward comment=\
    "NDS-BR-FWD-03 Allow Branch to HQ ICMP" connection-state=new \
    dst-address-list=HQ-LAN in-interface-list=LAN out-interface-list=WAN \
    protocol=icmp src-address-list=BRANCH-LAN
add action=accept chain=forward comment=\
    "NDS-BR-FWD-04 Allow HQ to Branch ICMP" connection-state=new \
    dst-address-list=BRANCH-LAN in-interface-list=WAN out-interface-list=LAN \
    protocol=icmp src-address-list=HQ-LAN
add action=accept chain=forward comment="NDS-BR-FWD-05 Allow DNS to HQ" \
    connection-state=new dst-address-list=HQ-DNS dst-port=53 \
    in-interface-list=LAN out-interface-list=WAN protocol=udp \
    src-address-list=BRANCH-LAN
add action=accept chain=forward comment=\
    "NDS-BR-FWD-06 Allow Branch Direct HTTP" connection-state=new \
    dst-address-list=SRV-WEB dst-port=80 in-interface-list=LAN \
    out-interface-list=WAN protocol=tcp src-address-list=BRANCH-LAN
add action=accept chain=forward comment=\
    "NDS-BR-FWD-07 Allow Branch HQ WAN HTTP" connection-state=new \
    dst-address-list=HQ-WAN-WEB dst-port=80 in-interface-list=LAN \
    out-interface-list=WAN protocol=tcp src-address-list=BRANCH-LAN
add action=drop chain=forward comment="NDS-BR-FWD-08 Default Drop" log=yes \
    log-prefix=NDS-DROP-FWD
/ip route
add disabled=no distance=1 dst-address=172.22.10.0/26 gateway=10.255.10.5 \
    routing-table=main
add comment="NDS-TEST Route to HQ WAN for DST-NAT" disabled=no distance=1 \
    dst-address=10.255.10.1/32 gateway=10.255.10.5 routing-table=main
/ip service
set ftp disabled=yes
set ssh address=192.168.56.0/24
set telnet disabled=yes
set www disabled=yes
set reverse-proxy disabled=yes
set winbox address=192.168.56.0/24
set api disabled=yes
set api-ssl disabled=yes
/system clock
set time-zone-autodetect=no time-zone-name=Asia/Makassar
/system identity
set name=NDS-CHR-BRANCH
/system ntp client
set enabled=yes
/system ntp client servers
add address=10.255.10.5
/system scheduler
add interval=1d name=NDS-DAILY-EXPORT on-event=nds-export policy=\
    ftp,read,write,policy,test start-date=2026-12-09 start-time=02:00:00
/tool netwatch
add comment="NDS-MON-01 HQ web server" down-script=\
    ":log warning \"NDS-NETWATCH HQ web DOWN\"" host=172.22.10.10 interval=\
    10s name=NDS-WEB-HQ port=80 src-address=172.22.20.1 type=tcp-conn \
    up-script=":log info \"NDS-NETWATCH HQ web UP\""
