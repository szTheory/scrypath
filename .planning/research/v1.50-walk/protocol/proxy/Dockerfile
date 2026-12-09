ARG ALPINE_IMAGE
FROM ${ALPINE_IMAGE}
RUN apk add --no-cache tinyproxy \
 && mkdir -p /var/log/tinyproxy && touch /var/log/tinyproxy/tinyproxy.log \
 && chown -R tinyproxy:tinyproxy /var/log/tinyproxy /run
COPY tinyproxy.conf /etc/tinyproxy/tinyproxy.conf
COPY allowlist.filter /etc/tinyproxy/filter
COPY entrypoint.sh /entrypoint.sh
RUN chmod 755 /entrypoint.sh
USER tinyproxy
LABEL scrypath.task="p200-walk"
EXPOSE 8888
ENTRYPOINT ["/entrypoint.sh"]
