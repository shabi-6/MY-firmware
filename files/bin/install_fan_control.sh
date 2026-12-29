#!/bin/sh
# Deprecated: fan control is baked into the firmware preset since
# 2026-12-29 (/usr/zz/fanctl.sh + /etc/init.d/fanctl + fan-state/fan-set
# CGI, enabled at first boot). Stub only; do not install the obsolete
# PID fan_control stack.
echo "fanctl is already built into MY firmware; nothing to install."
exit 0
