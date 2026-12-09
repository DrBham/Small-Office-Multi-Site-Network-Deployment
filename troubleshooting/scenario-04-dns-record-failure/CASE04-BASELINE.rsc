# 2026-12-09 22:45:33 by RouterOS 7.23.8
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
add name=POOL-HQ_LAN ranges=172.22.10.20-172.22.10.59
/ip dhcp-server
add address-pool=POOL-HQ_LAN interface=ether3 lease-time=1d name=DHCP-HQ-LAN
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
add interface=ether2 list=WAN
add interface=ether3 list=LAN
/ip address
add address=10.255.10.1/30 interface=ether2 network=10.255.10.0
add address=172.22.10.1/26 interface=ether3 network=172.22.10.0
/ip dhcp-client
add add-default-route=no interface=ether1 name=client1
/ip dhcp-server network
add address=172.22.10.0/26 dns-server=172.22.10.1 gateway=172.22.10.1
/ip dns
set allow-remote-requests=yes servers=1.1.1.1,8.8.8.8
/ip dns static
add address=172.22.10.10 comment="NDS-DNS-01 HQ web server" name=\
    intranet.nds.lab type=A
/ip firewall address-list
add address=192.168.56.0/24 comment="Management network" list=MGMT-NET
add address=172.22.10.0/26 comment="HQ LAN" list=HQ-LAN
add address=172.22.20.0/27 comment="Branch LAN" list=BRANCH-LAN
add address=172.22.10.10 comment="HQ Nginx" list=SRV-WEB
add address=172.22.10.0/26 comment="Site networks: HQ LAN" list=SITE-NETS
add address=172.22.20.0/27 comment="Site networks: Branch LAN" list=SITE-NETS
add address=10.255.10.0/29 comment="Site networks: WAN links" list=SITE-NETS
/ip firewall filter
add action=accept chain=input comment=\
    "NDS-HQ-INPUT-01 Allow Established Related" connection-state=\
    established,related,untracked
add action=drop chain=input comment="NDS-HQ-INPUT-02 Drop Invalid" \
    connection-state=invalid
add action=accept chain=input comment=\
    "NDS-HQ-INPUT-03 Allow WinBox SSH Management" dst-port=22,8291 \
    in-interface-list=MGMT protocol=tcp src-address-list=MGMT-NET
add action=accept chain=input comment="NDS-HQ-INPUT-04 Allow DHCP HQ LAN" \
    dst-port=67 in-interface-list=LAN protocol=udp
add action=accept chain=input comment="NDS-HQ-INPUT-05 Allow DNS HQ LAN" \
    dst-port=53 in-interface-list=LAN protocol=udp src-address-list=HQ-LAN
add action=accept chain=input comment="NDS-HQ-INPUT-06 Allow DNS Branch LAN" \
    dst-port=53 in-interface-list=WAN protocol=udp src-address-list=\
    BRANCH-LAN
add action=accept chain=input comment="NDS-HQ-INPUT-07 Allow ICMP HQ LAN" \
    in-interface-list=LAN protocol=icmp src-address-list=HQ-LAN
add action=accept chain=input comment="NDS-HQ-INPUT-08 Allow ICMP Branch LAN" \
    in-interface-list=WAN protocol=icmp src-address-list=BRANCH-LAN
add action=accept chain=input comment=\
    "NDS-HQ-INPUT-09 Allow ICMP ISP Neighbor" in-interface-list=WAN protocol=\
    icmp src-address=10.255.10.2
add action=drop chain=input comment=\
    "NDS-HQ-INPUT-10 Drop Other Management No Log" in-interface-list=MGMT
add action=drop chain=input comment="NDS-HQ-INPUT-11 Default Drop" log=yes \
    log-prefix=NDS-DROP-IN
add action=accept chain=forward comment=\
    "NDS-HQ-FWD-01 Allow Established Related" connection-state=\
    established,related,untracked
add action=drop chain=forward comment="NDS-HQ-FWD-02 Drop Invalid" \
    connection-state=invalid
add action=accept chain=forward comment=\
    "NDS-HQ-FWD-03 Allow HQ to Branch ICMP" connection-state=new \
    dst-address-list=BRANCH-LAN in-interface-list=LAN out-interface-list=WAN \
    protocol=icmp src-address-list=HQ-LAN
add action=accept chain=forward comment=\
    "NDS-HQ-FWD-04 Allow Branch to HQ ICMP" connection-state=new \
    dst-address-list=HQ-LAN in-interface-list=WAN out-interface-list=LAN \
    protocol=icmp src-address-list=BRANCH-LAN
add action=accept chain=forward comment=\
    "NDS-HQ-FWD-05 Allow Branch Direct HTTP" connection-nat-state=!dstnat \
    connection-state=new dst-address-list=SRV-WEB dst-port=80 \
    in-interface-list=WAN out-interface-list=LAN protocol=tcp \
    src-address-list=BRANCH-LAN
add action=accept chain=forward comment="NDS-HQ-FWD-06 Allow DST-NAT HTTP" \
    connection-nat-state=dstnat connection-state=new dst-address-list=SRV-WEB \
    dst-port=80 in-interface-list=WAN out-interface-list=LAN protocol=tcp
add action=accept chain=forward comment=\
    "NDS-HQ-FWD-07 Allow HQ LAN to Internet" connection-state=new \
    dst-address-list=!SITE-NETS in-interface-list=LAN out-interface-list=WAN \
    src-address-list=HQ-LAN
add action=drop chain=forward comment="NDS-HQ-FWD-08 Default Drop" log=yes \
    log-prefix=NDS-DROP-FWD
/ip firewall nat
add action=dst-nat chain=dstnat comment="NDS-NAT-01 Port Forward HTTP" \
    dst-address=10.255.10.1 dst-port=80 in-interface-list=WAN protocol=tcp \
    src-address-list=BRANCH-LAN to-addresses=172.22.10.10 to-ports=80
add action=accept chain=srcnat comment="NDS-HQ-NAT-02 No NAT between sites" \
    dst-address-list=SITE-NETS src-address-list=HQ-LAN
add action=masquerade chain=srcnat comment=\
    "NDS-HQ-NAT-03 Masquerade to Internet" out-interface-list=WAN \
    src-address-list=HQ-LAN
/ip route
add disabled=no distance=1 dst-address=172.22.20.0/27 gateway=10.255.10.2 \
    routing-table=main
add comment="NDS-DEFAULT Internet via ISP" dst-address=0.0.0.0/0 gateway=\
    10.255.10.2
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
set name=NDS-CHR-HQ
/system ntp client
set enabled=yes
/system ntp client servers
add address=10.255.10.2
/system scheduler
add interval=1d name=NDS-DAILY-EXPORT on-event=nds-export policy=\
    ftp,read,write,policy,test start-date=2026-12-09 start-time=02:00:00
