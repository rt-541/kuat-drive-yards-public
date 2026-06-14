#!/bin/bash
# keepalived notify: $3 = MASTER|BACKUP|FAULT. Enable Discord on MASTER only.
STATE="$3"
WANT=false
[ "$STATE" = "MASTER" ] && WANT=true
/usr/bin/python3 /opt/kuma-config/toggle_notification.py "$WANT" >> /var/log/kuma_notify.log 2>&1
