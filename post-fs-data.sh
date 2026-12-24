#!/system/bin/sh
# post-fs-data：屏蔽 BAA 服务文件并优雅停机
# 原则：
#   1. 绝不 kill / pkill 任何进程（强杀会导致 binder 死亡，触发 system_server 崩溃重启）
#   2. 绝不停用 BAA-charger（*charger* 服务负责充电协商）
#   3. bind 覆盖必须使用合法内容的桩文件（XML / RC 不能是 0 字节空文件）
#   4. 优先在 init(PID 1) 的挂载命名空间执行，避免挂载隔离导致屏蔽不生效
MODDIR=${0%/*}
D=/data/adb/baa_unlock
LOG=$D/module.log
STUB=$D/stubs

mkdir -p "$D" "$STUB" 2>/dev/null
exec >>"$LOG" 2>&1
echo "[$(date '+%m-%d %H:%M:%S')] post-fs-data start (v1.1.0)"

if [ -f "$D/disable" ]; then
  echo "disabled by flag"
  exit 0
fi

# 在 /data 下准备合法桩文件（不放 tmpfs，避免部分 VFS 模块问题）
NULL_BIN="$STUB/null"
NULL_XML="$STUB/null.xml"
NULL_RC="$STUB/null.rc"
[ -f "$NULL_BIN" ] || : > "$NULL_BIN"
cat > "$NULL_XML" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest version="1.0" type="device"/>
EOF
cat > "$NULL_RC" <<'EOF'
# masked by baa_unlock
EOF
chmod 644 "$NULL_BIN" "$NULL_XML" "$NULL_RC" 2>/dev/null

# 收集服务名（必须在覆盖 .rc 之前读取原文件）
SVCS=""
for rc in /vendor/etc/init/*antiaging*.rc /odm/etc/init/*antiaging*.rc; do
  [ -f "$rc" ] || continue
  for s in $(sed -n 's/^service[[:space:]]\+\([^[:space:]]\+\).*/\1/p' "$rc" 2>/dev/null); do
    case " $SVCS " in *" $s "*) ;; *) SVCS="$SVCS $s";; esac
  done
done
case " $SVCS " in *" batteryantiaging "*) ;; *) SVCS="$SVCS batteryantiaging";; esac
echo "collected services:$SVCS"

# 挂载封装：已挂载则跳过；优先 nsenter 到 PID 1
do_bind() {
  _src=$1; _dst=$2
  [ -e "$_dst" ] || { echo "target missing, skip: $_dst"; return 0; }
  if grep -q " ${_dst} " /proc/mounts 2>/dev/null; then
    echo "already mounted: $_dst"
    return 0
  fi
  if command -v nsenter >/dev/null 2>&1; then
    if nsenter -t 1 -m -- mount --bind "$_src" "$_dst" 2>/dev/null; then
      echo "nsenter bind ok: $_dst"
      return 0
    fi
    echo "nsenter bind failed, fallback to local mount: $_dst"
  fi
  if mount --bind "$_src" "$_dst" 2>/dev/null; then
    echo "local bind ok: $_dst"
  else
    echo "bind FAILED: $_dst"
  fi
}

do_bind "$NULL_BIN" /vendor/bin/hw/vendor.xiaomi.hardware.batteryantiaging-service
do_bind "$NULL_RC"  /vendor/etc/init/vendor.xiaomi.hardware.batteryantiaging-service.rc
do_bind "$NULL_XML" /vendor/etc/vintf/manifest/vendor.xiaomi.hardware.batteryantiaging.xml

# 仅优雅停止名字带“老化”语义的服务，跳过所有充电相关服务
for svc in $SVCS; do
  case "$svc" in
    *charger*|*Charger*) echo "skip charger service: $svc"; continue ;;
  esac
  case "$svc" in
    *antiaging*|*anti_aging*|*batteryaging*|*baa*)
      setprop ctl.stop "$svc" 2>/dev/null
      echo "ctl.stop sent: $svc (now $(getprop init.svc.$svc 2>/dev/null))"
      ;;
  esac
done

echo "post-fs-data done"
exit 0
