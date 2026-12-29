#!/bin/sh
L=/root/logs
mkdir -p $L
D=$(date +%Y-%m-%d)
logread > $L/syslog.$D.txt
dmesg > $L/dmesg.$D.txt
find $L -type f -mtime +7 -delete
