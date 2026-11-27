#!/bin/sh
# install-smartdns.sh — SmartDNS + LuCI 一键安装（apk/ipk 自适应，装完自动清理）
BARW=36                                                            # ← 进度条宽度(总行宽≈CORE那行)
dl() {
  # $1=保存文件名 $2=URL $3=标签
  T=$(curl -sIL -m 20 "$2" | tr -d '\r' | grep -i '^content-length:' | tail -n1 | tr -dc '0-9')
  curl -fsL -m 300 -o "$1" "$2" &
  P=$!
  while kill -0 $P 2>/dev/null; do
    S=$(wc -c < "$1" 2>/dev/null | tr -dc '0-9'); S=${S:-0}
    if [ -n "$T" ] && [ "$T" -gt 0 ]; then
      Q=$(( S * 100 / T )); [ "$Q" -gt 100 ] && Q=100
      N=$(( Q * BARW / 100 ))
      B=''; i=0
      while [ "$i" -lt "$BARW" ]; do if [ "$i" -lt "$N" ]; then B="$B#"; else B="$B."; fi; i=$((i+1)); done
      printf '\r>> 下载 %s [%s] %3d%%' "$3" "$B" "$Q"
    else
      printf '\r>> 下载 %s 已接收 %s KB   ' "$3" "$(( S / 1024 ))"
    fi
    sleep 0.2
  done
  wait $P && RR=0 || RR=1
  printf '\r%60s\r' ' '
  [ "$RR" = 0 ] && echo ">> $3 下载成功" || { echo "!! $3 下载失败"; return 1; }
}
if command -v apk >/dev/null 2>&1; then EXT="apk"; elif command -v opkg >/dev/null 2>&1; then EXT="ipk"; else echo "!! 无 apk/opkg"; exit 1; fi
M=$(uname -m)
case "$M" in
  x86_64)  ARCH="x86_64" ;;
  aarch64) ARCH="aarch64" ;;
  *) echo "!! 未适配架构: $M"; exit 1 ;;
esac
echo ">> 包管理器: $EXT  架构: $ARCH"
cd /tmp || { echo "!! /tmp 不可写"; exit 1; }
printf '>> 刷新软件源索引 '
if [ "$EXT" = "apk" ]; then apk update -q >/dev/null 2>&1; else opkg update >/dev/null 2>&1; fi
[ $? -eq 0 ] && echo '完成' || echo '失败(不影响本地安装)'
JS="https://data.jsdelivr.com/v1/packages/gh/pymumu/smartdns"
TAG=$(curl -fsSL -m 20 "$JS" 2>/dev/null | grep -o '"version": "[^"]*"' | grep -v -E 'RC|nightly|proxy' | head -n1 | grep -o 'Release[0-9.]*')
if [ -z "$TAG" ]; then
  echo "(jsdelivr 不通，改用 302 跳转法)"
  U="https://github.oneoro.de/https://github.com"
  TAG=$(curl -sS -o /dev/null -m 20 -w '%{redirect_url}' "$U/pymumu/smartdns/releases/latest" 2>/dev/null | grep -o 'tag/[^#?]*' | sed 's|^tag/||')
fi
[ -n "$TAG" ] || { echo "!! 版本探测失败"; exit 1; }
echo "最新正式版: [$TAG]"
U="https://github.oneoro.de/https://github.com"
E="$U/pymumu/smartdns/releases/expanded_assets/$TAG"
H=$(curl -fsSL --compressed -m 20 "$E") || { echo "!! 资产页获取失败"; exit 1; }
A=$(echo "$H" | grep -o "/pymumu/smartdns/releases/download/[^\"]*\.$EXT")
L=$(echo "$A" | grep -m1 "luci-app-smartdns\..*all-luci-all\.$EXT")
C=$(echo "$A" | grep -m1 "smartdns\..*${ARCH}-openwrt-all\.$EXT")
if [ -z "$L" ] || [ -z "$C" ]; then echo "!! 未找到匹配的包(架构=$ARCH 格式=$EXT)，现有:"; echo "$A"; exit 1; fi
F1=$(basename "$L")
F2=$(basename "$C")
echo "LUCI: $F1"
dl "$F1" "$U$L" "LUCI" || exit 1
echo "CORE: $F2"
dl "$F2" "$U$C" "CORE" || exit 1
if [ "$EXT" = "apk" ]; then
  apk add --allow-untrusted "./$F1" "./$F2" && R=OK || R=FAIL
else
  opkg install --force-downgrade --force-reinstall "./$F1" "./$F2" && R=OK || R=FAIL
fi
if [ "$R" = OK ]; then
  rm -f "$F1" "$F2" && echo ">> 安装成功，已清理安装包"
else
  echo "!! 安装失败，保留 $F1 $F2 供排查"
  exit 1
fi
