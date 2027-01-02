#!/bin/sh
# Guest WiFi password rotation (preset 2027-01-02).
#   guest-rotate.sh           cron daily 02:00; rotate only when expired
#                             (i.e. the password is >=5 days old)
#   guest-rotate.sh --force   rotate immediately (guest-wifi CGI)
#   guest-rotate.sh --init    first boot / state missing: record the
#                             existing SSID/key into the state file
#                             WITHOUT changing them (restored personal
#                             guest config keeps its password)
# State: /root/guest-wifi.json (600). SSID always read from UCI so a
# restored personal SSID is preserved; fresh installs get MY-guest
# from 63-guest-wifi.
STATE=/root/guest-wifi.json
FORCE=0
INIT=0
case "${1:-}" in
	--force|force) FORCE=1 ;;
	--init|init) INIT=1 ;;
esac

exec 9>/tmp/guest-rotate.lockfile
if command -v flock >/dev/null 2>&1; then
	flock -n 9 || exit 0
fi

ssid=$(uci -q get wireless.guest.ssid)
[ -n "$ssid" ] || ssid=MY-guest
now=$(date +%s)

# expires_at = first 02:00 local time at/after now+5days, matching the
# daily 02:00 cron judgement.
guest_expires() {
	target=$((now + 432000))
	h=$(date -d "@$target" +%H 2>/dev/null)
	m=$(date -d "@$target" +%M 2>/dev/null)
	s=$(date -d "@$target" +%S 2>/dev/null)
	case "$h$m$s" in
		*[!0-9]*|'') echo "$target" ;;
		*)
			h=$(echo "$h" | sed 's/^0*//'); [ -n "$h" ] || h=0
			m=$(echo "$m" | sed 's/^0*//'); [ -n "$m" ] || m=0
			s=$(echo "$s" | sed 's/^0*//'); [ -n "$s" ] || s=0
			sod=$((h * 3600 + m * 60 + s))
			if [ "$sod" -le 7200 ]; then
				echo $((target - sod + 7200))
			else
				echo $((target - sod + 86400 + 7200))
			fi
			;;
	esac
}

write_state() {
	# $1=password $2=expires_at
	umask 077
	tmp=$(mktemp /root/.guest-wifi.json.XXXXXX) || return 1
	printf '{"ssid":"%s","password":"%s","expires_at":%s,"rotated_at":%s}\n' \
		"$ssid" "$1" "$2" "$now" > "$tmp"
	chmod 600 "$tmp"
	mv "$tmp" "$STATE"
	chmod 600 "$STATE"
}

if [ "$INIT" = "1" ]; then
	[ -f "$STATE" ] && exit 0
	key=$(uci -q get wireless.guest.key)
	[ -n "$key" ] || exit 0
	write_state "$key" "$(guest_expires)"
	exit $?
fi

if [ "$FORCE" != "1" ] && [ -f "$STATE" ]; then
	expires=$(sed -n 's/.*"expires_at"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' "$STATE" | head -n 1)
	if [ -n "$expires" ] && [ "$now" -lt "$expires" ]; then
		exit 0
	fi
fi

pass=$(tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 12)
[ "${#pass}" = "12" ] || exit 1

uci set wireless.guest.key="$pass" || exit 1
uci commit wireless || exit 1
write_state "$pass" "$(guest_expires)" || exit 1

radio=$(uci -q get wireless.guest.device)
[ -n "$radio" ] || radio=radio1
if ! wifi reload "$radio" >/dev/null 2>&1; then
	wifi up "$radio" >/dev/null 2>&1 || exit 1
fi
exit 0
