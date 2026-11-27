#!/bin/sh
# Moto G6 (ali) Halium fix-ups, run ~2 minutes after boot by ali-fixups.timer.
log() { logger -t ali-fixups "$*"; }
a() { lxc-attach -n android -- "$@"; }

# 1) Android's netd replaces the host's routing rules ("unreachable" for everything
#    but its own fwmarks). NetworkManager owns networking here: stop netd, restore rules.
a /system/bin/setprop ctl.stop netd
sleep 3
for fam in -4 -6; do
  for p in 10000 13000 15000 16000 17000 32000; do
    while ip $fam rule del pref $p 2>/dev/null; do :; done
  done
  ip $fam rule add pref 32766 lookup main 2>/dev/null
  ip $fam rule add pref 32767 lookup default 2>/dev/null
done
log "netd stopped, routing rules restored"

# 2) Wi-Fi: start the built-in Pronto driver. Loading it early in boot resets the phone,
#    and /dev/wcnss_wlan must not be written first.
if ! ip link show wlan0 >/dev/null 2>&1; then
  echo sta > /sys/module/wlan/parameters/fwpath && log "wlan driver loaded"
  sleep 8
fi

# 3) The network indicator does not pick up an interface that appears late.
XDG_RUNTIME_DIR=/run/user/32011 runuser -u phablet -- \
  systemctl --user try-restart lomiri-indicator-network.service && log "indicator restarted"
