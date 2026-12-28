#!/bin/bash
if ! docker info >/dev/null 2>&1; then
  (nohup dockerd >/tmp/dockerd.log 2>&1 &)
  sleep 8
fi
timeout 200 docker pull swift:6.3-noble || true
exit 0
