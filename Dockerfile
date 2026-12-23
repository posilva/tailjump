FROM tailscale/tailscale:stable
RUN apk add --no-cache openssh-client openssh-server curl iputils bind-tools dnsmasq \
    && adduser -D -s /bin/sh tailjump \
    && passwd -d tailjump \
    && printf 'Welcome to the Tailjump box.\n' > /etc/motd \
    && printf '\ncase $- in *i*) cat /etc/motd ;; esac\n' >> /etc/profile
COPY scripts/entrypoint.sh /entrypoint.sh
ENTRYPOINT ["/entrypoint.sh"]
