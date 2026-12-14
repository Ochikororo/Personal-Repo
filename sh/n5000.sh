#!/bin/sh

echo '>> [1/4] 安装 SmartDNS'
curl -fsSL -m 30 https://cdn.jsdelivr.net/gh/Ochikororo/Personal-Repo@main/sh/install-smartdns.sh | sh
#curl -fsSL -m 30 https://raw.githubusercontent.com/Ochikororo/Personal-Repo/main/sh/install-smartdns.sh | sh

echo '>> [2/4] 安装 openssh-sftp-server iperf3'
opkg update
opkg install openssh-sftp-server iperf3
#dnsmasq-full luci-proto-wireguard

echo '>> [3/4] 拉取 v2ray / passwall / smartdns 配置'
DROPBEAR_PASSWORD='admin' scp -o StrictHostKeyChecking=no 'root@192.168.50.9:/usr/share/v2ray/*.dat' /usr/share/v2ray/
DROPBEAR_PASSWORD='admin' scp -o StrictHostKeyChecking=no 'root@192.168.50.9:/etc/config/passwall' /etc/config/
DROPBEAR_PASSWORD='admin' scp -o StrictHostKeyChecking=no 'root@192.168.50.9:/etc/passwall/rules/*' /etc/passwall/rules/

DROPBEAR_PASSWORD='admin' scp -o StrictHostKeyChecking=no 'root@192.168.50.5:/etc/config/smartdns' /etc/config/
DROPBEAR_PASSWORD='admin' scp -o StrictHostKeyChecking=no 'root@192.168.50.5:/etc/smartdns/custom.conf' /etc/smartdns/

echo '>> [4/4] 应用 uci 配置并重启服务'
#uci set passwall.@global_app[0].gh_proxy_url='https://github.oneoro.de/'
uci set smartdns.@smartdns[0].proxy_server='socks5://127.0.0.1:1070'
uci commit smartdns && /etc/init.d/smartdns restart

uci set passwall.@global[0].direct_dns='127.0.0.1:5553'
#uci set passwall.@global[0].remote_dns='192.168.88.1:6553'

nid() { uci -q show passwall | sed -n "s/^passwall\.\([^.]*\)\.remarks='$1'$/\1/p"; }
uci set passwall.socks_home=socks
uci set passwall.socks_home.enabled='1'
uci set passwall.socks_home.port='1888'
uci set passwall.socks_home.http_port='0'
uci set passwall.socks_home.node="$(nid 'Home🌏ct')"
uci set passwall.socks_home.log='0'
uci set passwall.socks_home.enable_autoswitch='1'
uci set passwall.socks_home.backup_node_add_mode='manual'
uci -q delete passwall.socks_home.autoswitch_backup_node
uci add_list passwall.socks_home.autoswitch_backup_node="$(nid 'Home🌏ct2')"
uci add_list passwall.socks_home.autoswitch_backup_node="$(nid 'Home🌏cu')"
uci set passwall.socks_home.autoswitch_testing_time='30'
uci set passwall.socks_home.autoswitch_connect_timeout='3'
uci set passwall.socks_home.autoswitch_retry_num='1'
uci set passwall.socks_home.autoswitch_restore_switch='1'
uci set passwall.socks_home.autoswitch_probe_url='http://192.168.50.199/generate_204'

uci set passwall.myshunt.Direct='socks_home'
uci set passwall.myshunt.Direct_fakedns='1'

uci commit passwall && /etc/init.d/passwall restart
