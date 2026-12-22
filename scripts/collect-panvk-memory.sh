#!/bin/sh
# Start this once before launching the desktop. It logs until stopped or until
# the optional command exits.

set -u

OUT="${1:-panvk-memory-$(date +%Y%m%d-%H%M%S).log}"
shift 1 2>/dev/null || true

trap 'exit 0' INT TERM HUP

{
   echo "== collector start $(date -Is)"
   echo "== command=$*"
} >> "$OUT"

CHILD_PID=
if [ "$#" -gt 0 ]; then
   "$@" >> "$OUT.child" 2>&1 &
   CHILD_PID=$!
fi

while true; do
   {
      echo "== $(date +%T)"
      grep -E '^(MemTotal|MemFree|MemAvailable|Cached|AnonPages|Mapped|Shmem|SUnreclaim|VmallocUsed|PageTables|SwapTotal|SwapFree):' /proc/meminfo 2>/dev/null

      ps -eo pid,rss,comm 2>/dev/null | sort -k2 -nr | head -n 12 |
         awk 'NR == 1 { print "-- top-rss" } { print }'

      ps -eo pid,comm 2>/dev/null |
         while read -r pid comm; do
            case "$comm" in
               plasmashell|ksplashqml|firefox|Xwayland|Xorg|kwin_wayland|kwin_x11|kwin*)
                  if [ -r "/proc/$pid/status" ]; then
                     echo "-- pid=$pid comm=$comm"
                     grep -E '^(Name|VmRSS|RssAnon|RssFile|RssShmem|VmSwap):' "/proc/$pid/status" 2>/dev/null
                     echo "-- smaps-top"
                     awk '/^[0-9a-f]+-[0-9a-f]+ /{n=$6} /^Rss:/{r[n]+=$2} END{for(k in r) print r[k], k}' "/proc/$pid/smaps" 2>/dev/null |
                        sort -rn | head -n 8
                  fi
                  ;;
            esac
         done
   } >> "$OUT"

   if [ -n "$CHILD_PID" ] && ! kill -0 "$CHILD_PID" 2>/dev/null; then
      wait "$CHILD_PID" 2>/dev/null || true
      echo "== child exited $(date -Is)" >> "$OUT"
      exit 0
   fi

   sleep 1
done
