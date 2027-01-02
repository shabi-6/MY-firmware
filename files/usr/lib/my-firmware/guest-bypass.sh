#!/bin/sh
# Guest (br-guest) bypasses PassWall redirect: identity DNAT in an earlier NAT
# chain wins over PassWall dstnat redirect, so guest traffic goes direct via
# WAN NAT and guest input stays DHCP/DNS only. Without this, PassWall
# redirects guest DNS/TCP to router ports that the guest zone rejects.
# Loaded as a fw4 script include (firewall.guest_bypass), so it is re-applied
# on every firewall reload.
nft delete table inet guestbypass 2>/dev/null
nft -f - <<'EOF'
table inet guestbypass {
	chain prerouting_nat {
		type nat hook prerouting priority dstnat - 2; policy accept;
		iifname "br-guest" ip protocol tcp counter dnat ip to ip daddr
		iifname "br-guest" ip protocol udp udp dport != 67 counter dnat ip to ip daddr
	}
}
EOF
