#!/bin/sh
# Drop all inbound traffic except loopback, replies, ICMP and SSH.
# Public services are reached through the Cloudflare tunnel on loopback.
for ipt in iptables ip6tables; do
  $ipt -N RH_IN 2>/dev/null; $ipt -F RH_IN
  $ipt -A RH_IN -i lo -j ACCEPT
  $ipt -A RH_IN -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
  if [ "$ipt" = iptables ]; then $ipt -A RH_IN -p icmp -j ACCEPT; else $ipt -A RH_IN -p ipv6-icmp -j ACCEPT; fi
  $ipt -A RH_IN -p tcp --dport 22 -j ACCEPT
  $ipt -A RH_IN -j DROP
  $ipt -C INPUT -j RH_IN 2>/dev/null || $ipt -I INPUT 1 -j RH_IN
done
