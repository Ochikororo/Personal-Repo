#!/bin/sh
# install-smartdns.sh — SmartDNS + LuCI 一键安装（apk/ipk 自适应，装完自动清理）
dl() {
  # $1=保存文件名 $2=URL $3=标签
  echo ">> 下载 $3 ..."
  curl -#fL -m 300 -o "$1" "$2"
  if [ $? -eq 0 ]; then
    printf '\r\033[2A\033[J'
    echo ">> $3 下载成功"
    return 0
  else
    echo "!! $3 下载失败"
    return 1
  fi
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
  OUT=$(opkg install --force-downgrade --force-reinstall "./$F1" "./$F2" 2>&1); RC=$?
  echo "$OUT"
  ERR=$(echo "$OUT" | grep '^ \* ' | grep -v 'resolve_conffiles:')
  CNF=$(echo "$OUT" | grep -c 'resolve_conffiles:')
  if [ "$RC" = 0 ]; then
    R=OK
  elif [ -z "$ERR" ] && [ "$CNF" -gt 0 ]; then
    echo ">> 本地改过的配置已保留旧版，新版默认配置另存为 *-opkg 供参考"
    R=OK
  else
    R=FAIL
  fi
fi
if [ "$R" = OK ]; then
  rm -f "$F1" "$F2" && echo ">> 安装成功，已清理安装包"
else
  echo "!! 安装失败，保留 $F1 $F2 供排查"
  exit 1
fi
