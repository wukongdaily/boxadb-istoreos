#!/bin/sh
# boxadb-istoreos ipk packaging for iStoreOS 24.10 (opkg).
# Same files/ frontend/bridge/pair as the apk build; only the packaging layer
# differs: opkg control + conffiles + postinst/prerm/postrm, meta json under
# usr/lib/opkg/meta, tar container via scripts/ipk-pack.py (USTAR, no PAX).
#
# Usage: FROM=<fnos-app-dir> ./build-ipk.sh   # pair/ + frontend both from the fnOS repo
# Env:   PKG_VERSION / PKG_RELEASE
set -eu

PKG_NAME=boxadb
PKG_VERSION=${PKG_VERSION:-0.1.0}
APP_VERSION=${APP_VERSION:-0.1.30}    # shown on the in-app About page (v+this)
PKG_RELEASE=${PKG_RELEASE:-2}
PKG_ARCH=${PKG_ARCH:-all}
FROM=${FROM:-}
DESKTOP=${DESKTOP:-}
ROOT=$(cd "$(dirname "$0")" && pwd)
STAGING="$ROOT/staging-ipk"
DATA="$STAGING/data"
CONTROL="$STAGING/control"
DESC="boxadb - Android TV/box wireless ADB assistant for iStoreOS"

# ---- 1. assemble data tree (identical to the apk build) ----
rm -rf "$STAGING"
mkdir -p "$DATA"

cp -R "$ROOT/files/"* "$DATA/"

mkdir -p "$DATA/www/luci-static/resources/view/boxadb"
cp -R "$ROOT/htdocs/luci-static/resources/view/boxadb/"* "$DATA/www/luci-static/resources/view/boxadb/"

# pair/ (protocol source of truth) and the frontend (www) both come from the fnOS
# repo (now standalone, latest UI); bridge.js / devices.js are iStoreOS's own copies.
# fnOS-only www/fnos/ is not copied — its guarded dynamic import simply hides the NAS picker.
if [ -n "$FROM" ]; then
	mkdir -p "$DATA/usr/share/boxadb"
	cp -R "$FROM/server/pair" "$DATA/usr/share/boxadb/"
	mkdir -p "$DATA/usr/share/boxadb/www"
	cp "$FROM/www/index.html" "$DATA/usr/share/boxadb/www/"
	cp -R "$FROM/www/css" "$FROM/www/js" "$FROM/www/assets" "$DATA/usr/share/boxadb/www/"
	sed -i.bak 's|github.com/wukongdaily/boxadb-fnos|github.com/wukongdaily/boxadb-istoreos|g' "$DATA/usr/share/boxadb/www/index.html" && rm -f "$DATA/usr/share/boxadb/www/index.html.bak"
	# about page branding: fnOS 版 -> iStoreOS 版（标题行 + 正文描述行）
	sed -i.bak 's|盒子助手 · BoxADB（飞牛 fnOS 版）|盒子助手 · BoxADB（iStoreOS版）|g' "$DATA/usr/share/boxadb/www/index.html" && rm -f "$DATA/usr/share/boxadb/www/index.html.bak"
	sed -i.bak 's|装在你的飞牛 NAS 上|装在 iStoreOS 路由器上|g' "$DATA/usr/share/boxadb/www/index.html" && rm -f "$DATA/usr/share/boxadb/www/index.html.bak"
	# compact the remote-control layout (was too tall)
	cat >> "$DATA/usr/share/boxadb/www/css/style.css" <<'CSS'

/* iStoreOS: 遥控器布局压缩（减少纵向高度） */
.remote-wrap{gap:20px}
.remote{padding:16px;max-width:260px;border-radius:22px}
.remote-top{margin-bottom:10px}
.vol-row{margin-bottom:10px}
.rkey{width:46px;height:46px;font-size:15px}
.nav-row,.media-row{margin-top:8px;gap:8px}
.dpad{width:150px;height:150px}
CSS
fi

# version file the bridge reads at runtime (about page shows "v"+this)
mkdir -p "$DATA/usr/share/boxadb"
printf '%s' "$APP_VERSION" > "$DATA/usr/share/boxadb/version"

# TLS 证书由设备首启时 gen-tls.sh 按当前 LAN IP 动态生成（含 serverAuth），构建期不内置

# ---- 2. iStore app store metadata (opkg path: usr/lib/opkg/meta) ----
mkdir -p "$DATA/usr/lib/opkg/meta"
if [ -n "$FROM" ] && [ -f "$FROM/www/assets/logo.png" ]; then
	mkdir -p "$DATA/www/luci-static/resources/app-icons"
	cp "$FROM/www/assets/logo.png" "$DATA/www/luci-static/resources/app-icons/$PKG_NAME.png"
fi
cat > "$DATA/usr/lib/opkg/meta/$PKG_NAME.json" <<EOF
{
  "name": "$PKG_NAME",
  "title": "盒子助手",
  "title_en": "boxadb",
  "entry": "/cgi-bin/luci/admin/services/boxadb",
  "author": "wukongdaily",
  "website": "https://github.com/wukongdaily/boxadb-istoreos",
  "version": "$APP_VERSION",
  "release": $PKG_RELEASE,
  "arch": ["x86_64", "aarch64"],
  "description": "Android 盒子/电视的网页 ADB 助手：无线配对、安装应用、终端、文字输入、遥控器。",
  "description_en": "Web ADB assistant for Android TV boxes: wireless pairing, install, terminal, text input, remote.",
  "uci": "boxadb",
  "tags": ["tools"],
  "depends": ["boxadb"]
}
EOF

chmod 755 "$DATA/etc/init.d/$PKG_NAME" "$DATA/usr/share/boxadb/detect-runtime.sh" "$DATA/usr/share/boxadb/gen-tls.sh" "$DATA/etc/hotplug.d/mount/99-$PKG_NAME" 2>/dev/null || true

# ---- 3. opkg control dir ----
mkdir -p "$CONTROL"
cat > "$CONTROL/control" <<EOF
Package: $PKG_NAME
Version: $PKG_VERSION-$PKG_RELEASE
Architecture: $PKG_ARCH
Maintainer: wukongdaily
Section: utils
Description: $DESC
EOF

echo "/etc/config/$PKG_NAME" > "$CONTROL/conffiles"

cat > "$CONTROL/postinst" <<EOF
#!/bin/sh
[ -n "\${IPKG_INSTROOT}" ] && exit 0
if [ -x /etc/init.d/$PKG_NAME ]; then
    /etc/init.d/$PKG_NAME enable
    /etc/init.d/$PKG_NAME start
fi
rm -f /tmp/luci-indexcache*
rm -rf /tmp/luci-modulecache*
killall -HUP rpcd 2>/dev/null
exit 0
EOF

cat > "$CONTROL/prerm" <<EOF
#!/bin/sh
[ -n "\${IPKG_INSTROOT}" ] && exit 0
if [ -x /etc/init.d/$PKG_NAME ]; then
    /etc/init.d/$PKG_NAME stop
    /etc/init.d/$PKG_NAME disable
fi
exit 0
EOF

cat > "$CONTROL/postrm" <<EOF
#!/bin/sh
rm -f /tmp/luci-indexcache*
rm -rf /tmp/luci-modulecache*
killall -HUP rpcd 2>/dev/null
exit 0
EOF

# ---- 4. pack ----
OUT="$ROOT/${PKG_NAME}_${PKG_VERSION}-${PKG_RELEASE}_${PKG_ARCH}.ipk"
rm -f "$OUT"
python3 "$ROOT/scripts/ipk-pack.py" "$DATA" "$CONTROL" "$OUT"
echo "[ok] $OUT"
