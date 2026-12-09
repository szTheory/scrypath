#!/bin/sh
# One log line per request goes to stdout so `docker logs` is the egress audit.
tail -F /var/log/tinyproxy/tinyproxy.log &
exec tinyproxy -d -c /etc/tinyproxy/tinyproxy.conf
