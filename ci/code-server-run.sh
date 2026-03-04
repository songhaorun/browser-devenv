#!/usr/bin/with-contenv bash

exec s6-setuidgid abc \
  /usr/bin/code-server \
    --bind-addr 0.0.0.0:8080 \
    --config /config/.config/code-server/config.yaml \
    --user-data-dir /config/.local/share/code-server \
    /workspace/project
