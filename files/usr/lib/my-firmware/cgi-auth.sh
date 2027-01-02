#!/bin/sh
# Shared LuCI-session authentication for /www/cgi-bin/* (2027-01-02).
#
# The credential is the LuCI sysauth cookie, whose value is the rpcd
# ubus_rpc_session id. Browsers logged into LuCI send it automatically
# (same origin); the companion app sends "Cookie: sysauth=<session id>"
# after its ubus session login. Validation asks rpcd whether that
# session may call uci/get: unauthenticated/fake sessions get
# {"access": false} (verified on device 2027-01-02), a root login
# (LuCI or app, rpcd login read/write='*') gets true. Changing the
# backend password + re-login therefore rotates the credential; old
# sessions expire with rpcd.
#
# Shell CGIs:  . /usr/lib/my-firmware/cgi-auth.sh
#              my_cgi_require_auth || exit 0
# Python CGIs: run "/bin/sh /usr/lib/my-firmware/cgi-auth.sh --check"
#              and emit 401 themselves when it exits non-zero.

my_cgi_session_id() {
	# X-Sysauth header (LuCI pages: cookie path=/cgi-bin/luci/ is not
	# sent to /cgi-bin/*, so dashboard/cat XHR pass L.env.sessionid).
	if [ -n "${HTTP_X_SYSAUTH:-}" ]; then
		printf '%s' "$HTTP_X_SYSAUTH"
		return 0
	fi
	# ?auth=<session> fallback for callers that cannot set headers.
	case "${QUERY_STRING:-}" in
		auth=*|*\&auth=*)
			local q=${QUERY_STRING##*auth=}
			q=${q%%&*}
			[ -n "$q" ] && { printf '%s' "$q"; return 0; }
			;;
	esac
	# Extract sysauth / sysauth_https / sysauth_http from Cookie header.
	local cookie part name value
	cookie="; ${HTTP_COOKIE:-}"
	while [ -n "$cookie" ]; do
		part=${cookie%%;*}
		cookie=${cookie#*;}
		[ "$cookie" = "$part" ] && cookie=""
		part=$(printf '%s' "$part" | sed 's/^ *//; s/ *$//')
		name=${part%%=*}
		value=${part#*=}
		case "$name" in
			sysauth|sysauth_https|sysauth_http)
				printf '%s' "$value"
				return 0
				;;
		esac
	done
	return 1
}

my_cgi_authed() {
	local sid
	sid=$(my_cgi_session_id) || return 1
	# Whitelist before the id is embedded in JSON for ubus.
	case "$sid" in
		''|*[!A-Za-z0-9_-]*) return 1 ;;
	esac
	[ "${#sid}" -ge 16 ] && [ "${#sid}" -le 64 ] || return 1
	ubus -t 3 call session access \
		"{\"ubus_rpc_session\":\"$sid\",\"scope\":\"ubus\",\"object\":\"uci\",\"function\":\"get\"}" \
		2>/dev/null | grep -q '"access":[[:space:]]*true'
}

my_cgi_require_auth() {
	if my_cgi_authed; then
		return 0
	fi
	echo "Status: 401 Unauthorized"
	echo "Content-Type: application/json"
	echo "Cache-Control: no-store"
	echo
	echo '{"error":"unauthorized"}'
	return 1
}

# Direct execution (python CGIs): --check only reports via exit code.
case "${0##*/}" in
	cgi-auth.sh)
		if [ "${1:-}" = "--check" ]; then
			my_cgi_authed
			exit $?
		fi
		;;
esac
