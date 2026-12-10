#!/bin/sh
# Toi uu RAM: zram (swap nen) + sysctl. Idempotent.
LOG=/var/log/ram-tuning.log
exec >> "$LOG" 2>&1
echo "=== ram-tuning start $(date -u) ==="
MEM_KB=$(awk '/MemTotal/{print $2}' /proc/meminfo)
echo "MemTotal: ${MEM_KB} kB"

ZRAM_OK=0
if grep -q zram0 /proc/swaps 2>/dev/null; then
  echo "zram0: da bat san"
  ZRAM_OK=1
else
  MODPROBE=$(command -v modprobe || echo /sbin/modprobe)
  if "$MODPROBE" zram 2>/dev/null; then
    if [ ! -e /dev/zram0 ] && [ -e /sys/block/zram0/dev ]; then
      MAJMIN=$(cat /sys/block/zram0/dev); M=${MAJMIN%:*}; N=${MAJMIN#*:}
      mknod /dev/zram0 b "$M" "$N" 2>/dev/null
    fi
    if [ -e /dev/zram0 ]; then
      SIZE=$(( MEM_KB * 1024 / 2 ))
      echo "$SIZE" > /sys/block/zram0/disksize 2>/dev/null
      if mkswap /dev/zram0 >/dev/null 2>&1 && swapon -p 100 /dev/zram0 2>/dev/null; then
        echo "zram0: OK size=$((SIZE/1024/1024))MB priority=100"; ZRAM_OK=1
      fi
    fi
  else
    echo "modprobe zram: KHONG load duoc"
  fi
fi
[ "$ZRAM_OK" = "0" ] && echo "zram: KHONG kich hoat duoc"
for kv in vm.swappiness=100 vm.vfs_cache_pressure=50 vm.overcommit_memory=1 vm.min_free_kbytes=32768 vm.page-cluster=0 vm.dirty_background_ratio=5 vm.dirty_ratio=10; do
  sysctl -w "$kv" 2>/dev/null || true
done
echo "--- ket qua ---"
free -m 2>/dev/null || true
cat /proc/swaps
