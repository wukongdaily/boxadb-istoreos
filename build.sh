#!/bin/sh
# boxadb-istoreos packaging: SDK-free APKv3 via apk mkpkg (OpenWrt package-pack.mk layout)
#
# Usage:
#   ./build.sh                       # build via Docker (alpine:edge)
#   FROM=<fnos-app-dir> ./build.sh   # pair/ + frontend both from the fnOS repo
#   ./build.sh --assemble-only       # only assemble staging/
#   APK_BIN=<apk-with-mkpkg> ./build.sh
#
# Env: PKG_VERSION / PKG_RELEASE / PKG_ARCH / FROM
set -eu

PKG_NAME=boxadb
PKG_VERSION=${PKG_VERSION:-0.1.0}
APP_VERSION=${APP_VERSION:-0.1.30}    # shown on the in-app About page (v+this)
PKG_RELEASE=${PKG_RELEASE:-18}
PKG_ARCH=${PKG_ARCH:-noarch}          # apk v3 rejects "all" (opkg-era name)
FROM=${FROM:-}
DESKTOP=${DESKTOP:-}
ROOT=$(cd "$(dirname "$0")" && pwd)
STAGING="$ROOT/staging"
DATA="$STAGING/data"
SCRIPTS="$STAGING/scripts"
DESC="boxadb - Android TV/box wireless ADB assistant for iStoreOS"

# ---- 1. assemble data tree (final install paths on device) ----
rm -rf "$STAGING"
mkdir -p "$DATA"

cp -R "$ROOT/files/"* "$DATA/"

mkdir -p "$DATA/www/luci-static/resources/view/boxadb"
cp -R "$ROOT/htdocs/luci-static/resources/view/boxadb/"* "$DATA/www/luci-static/resources/view/boxadb/"

# pair/ (protocol source of truth) and the frontend (www) both come from the fnOS
# repo, which is now standalone and tracks the latest UI. bridge.js / devices.js are
# iStoreOS's own copies living in files/. The fnOS-only www/fnos/ dir (gateway/NAS
# picker) is intentionally NOT copied: app.js loads it via a guarded dynamic import,
# so its absence simply hides the NAS picker.
if [ -n "$FROM" ]; then
	mkdir -p "$DATA/usr/share/boxadb"
	cp -R "$FROM/server/pair" "$DATA/usr/share/boxadb/"
	mkdir -p "$DATA/usr/share/boxadb/www"
	cp "$FROM/www/index.html" "$DATA/usr/share/boxadb/www/"
	cp -R "$FROM/www/css" "$FROM/www/js" "$FROM/www/assets" "$DATA/usr/share/boxadb/www/"
	# footer GitHub icon points to this repo, not the fnOS main repo
	sed -i.bak 's|github.com/wukongdaily/boxadb-fnos|github.com/wukongdaily/boxadb-istoreos|g' "$DATA/usr/share/boxadb/www/index.html" && rm -f "$DATA/usr/share/boxadb/www/index.html.bak"

	# iStoreOS-specific frontend tweaks (build-time, fnOS real source untouched):
	#  - about page branding: fnOS 版 -> iStoreOS 版（标题行 + 正文描述行）
	sed -i.bak 's|盒子助手 · BoxADB（飞牛 fnOS 版）|盒子助手 · BoxADB（iStoreOS版）|g' "$DATA/usr/share/boxadb/www/index.html" && rm -f "$DATA/usr/share/boxadb/www/index.html.bak"
	sed -i.bak 's|装在你的飞牛 NAS 上|装在 iStoreOS 路由器上|g' "$DATA/usr/share/boxadb/www/index.html" && rm -f "$DATA/usr/share/boxadb/www/index.html.bak"
	#  - compact the remote-control layout (was too tall)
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

# ---- 2. iStore app store metadata (meta.mk JsonInfo layout) ----
mkdir -p "$DATA/lib/apk/meta"
if [ -n "$FROM" ] && [ -f "$FROM/www/assets/logo.png" ]; then
	mkdir -p "$DATA/www/luci-static/resources/app-icons"
	cp "$FROM/www/assets/logo.png" "$DATA/www/luci-static/resources/app-icons/$PKG_NAME.png"
fi
cat > "$DATA/lib/apk/meta/$PKG_NAME.json" <<EOF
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

# ---- 3. apk package metadata ----
mkdir -p "$DATA/lib/apk/packages"
find "$DATA" \( -type f -o -type l \) -not -path "$DATA/lib/apk/packages/*" \
    | sed "s|^$DATA||" | sort > "$DATA/lib/apk/packages/$PKG_NAME.list"
echo "/etc/config/$PKG_NAME" > "$DATA/lib/apk/packages/$PKG_NAME.conffiles"
CSUM=$(sha256sum "$DATA/etc/config/$PKG_NAME" 2>/dev/null | awk '{print $1}' \
    || shasum -a 256 "$DATA/etc/config/$PKG_NAME" | awk '{print $1}')
echo "/etc/config/$PKG_NAME $CSUM" > "$DATA/lib/apk/packages/$PKG_NAME.conffiles_static"

chmod 755 "$DATA/etc/init.d/$PKG_NAME" "$DATA/usr/share/boxadb/detect-runtime.sh" "$DATA/usr/share/boxadb/gen-tls.sh" "$DATA/etc/hotplug.d/mount/99-$PKG_NAME" 2>/dev/null || true

# ---- 4. lifecycle scripts (apk naming, not opkg postinst/prerm) ----
mkdir -p "$SCRIPTS"

for s in post-install post-upgrade; do
cat > "$SCRIPTS/$s" <<EOF
#!/bin/sh
[ -n "\${IPKG_INSTROOT}" ] && exit 0
if [ -x /etc/init.d/$PKG_NAME ]; then
    /etc/init.d/$PKG_NAME enable 2>/dev/null
    /etc/init.d/$PKG_NAME start 2>/dev/null
fi
rm -f /tmp/luci-indexcache*
rm -rf /tmp/luci-modulecache*
killall -HUP rpcd 2>/dev/null
exit 0
EOF
done

cat > "$SCRIPTS/pre-deinstall" <<EOF
#!/bin/sh
[ -n "\${IPKG_INSTROOT}" ] && exit 0
if [ -x /etc/init.d/$PKG_NAME ]; then
    /etc/init.d/$PKG_NAME stop 2>/dev/null
    /etc/init.d/$PKG_NAME disable 2>/dev/null
fi
exit 0
EOF

cat > "$SCRIPTS/post-deinstall" <<EOF
#!/bin/sh
rm -f /tmp/luci-indexcache*
rm -rf /tmp/luci-modulecache*
killall -HUP rpcd 2>/dev/null
exit 0
EOF
chmod 755 "$SCRIPTS"/*

if [ "${1:-}" = "--assemble-only" ]; then
    echo "[ok] staging assembled: $STAGING"
    exit 0
fi

# ---- 5. pack ----
OUT="$ROOT/$PKG_NAME-$PKG_VERSION-r$PKG_RELEASE.apk"

if [ -n "${APK_BIN:-}" ]; then
    "$APK_BIN" mkpkg \
        --xattrs=no \
        --info "name:$PKG_NAME" \
        --info "version:$PKG_VERSION-r$PKG_RELEASE" \
        --info "arch:$PKG_ARCH" \
        --info "description:$DESC" \
        --info "license:GPL-3.0" \
        --info "maintainer:wukongdaily" \
        --script "post-install:$SCRIPTS/post-install" \
        --script "post-upgrade:$SCRIPTS/post-upgrade" \
        --script "pre-deinstall:$SCRIPTS/pre-deinstall" \
        --script "post-deinstall:$SCRIPTS/post-deinstall" \
        --files "$DATA" --output "$OUT"
elif command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    # mkpkg requires root and is not available in the on-device apk binary
    docker run --rm -v "$ROOT:/work" -v "$STAGING:/staging" alpine:edge sh -ec "
        apk add --quiet apk-tools
        chown -R 0:0 /staging/data /staging/scripts
        apk mkpkg \
            --xattrs=no \
            --info 'name:$PKG_NAME' \
            --info 'version:$PKG_VERSION-r$PKG_RELEASE' \
            --info 'arch:$PKG_ARCH' \
            --info 'description:$DESC' \
            --info 'license:GPL-3.0' \
            --info 'maintainer:wukongdaily' \
            --script 'post-install:/staging/scripts/post-install' \
            --script 'post-upgrade:/staging/scripts/post-upgrade' \
            --script 'pre-deinstall:/staging/scripts/pre-deinstall' \
            --script 'post-deinstall:/staging/scripts/post-deinstall' \
            --files /staging/data \
            --output /work/$(basename "$OUT")
    "
else
    echo "[err] needs docker or APK_BIN pointing to apk-tools v3 (mkpkg requires root)" >&2
    exit 1
fi

echo "[ok] $OUT"
