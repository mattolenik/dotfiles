#!/bin/sh
# Emits memory and swap usage (GiB, floats) as yambar script-module tags.
# Runs continuously; one transaction every 2 seconds.
while :; do
  awk '
    /^MemTotal:/     { mt = $2 }
    /^MemAvailable:/ { ma = $2 }
    /^SwapTotal:/    { st = $2 }
    /^SwapFree:/     { sf = $2 }
    END {
      g = 1024 * 1024
      printf "mem_used|float|%.1f\n",  (mt - ma) / g
      printf "mem_total|float|%.1f\n", mt / g
      printf "mem_pct|range:0-100|%d\n", (mt - ma) * 100 / mt
      printf "swap_used|float|%.1f\n",  (st - sf) / g
      printf "swap_total|float|%.1f\n", st / g
      printf "swap_pct|range:0-100|%d\n", st ? (st - sf) * 100 / st : 0
      print ""
    }' /proc/meminfo
  sleep 2
done
