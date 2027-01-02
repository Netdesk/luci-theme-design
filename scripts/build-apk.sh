#!/bin/sh
# 直接从仓库产出一个可安装的 .apk，不需要 OpenWrt SDK。
#   macOS / Linux：DRY_RUN=1 sh scripts/build-apk.sh   # 只校验清单，不产包
#   有 apk-tools： sh scripts/build-apk.sh             # 产出 dist/*.apk
#   Docker：      docker run --rm -v "$PWD":/src -w /src alpine:edge \
#                   sh -ec 'apk add --no-cache apk-tools; sh ./scripts/build-apk.sh'
#
# 本主题是 noarch 静态资源包，install 映射与 buildroot 里 luci.mk 完全一致：
#   htdocs/  -> /www
#   ucode/   -> /usr/share/ucode/luci
#   luasrc/  -> /usr/lib/lua/luci
#   root/    -> /
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DATE="${BUILD_DATE:-$(TZ="${TZ:-Asia/Shanghai}" date +%Y%m%d)}"
BASE="$(tr -d '[:space:]' < "$ROOT/VERSION")"

# 版本号格式：<n>.<n>[.<n>...]，不允许出现 -r、空格或下划线
case "$BASE" in
	''|*[!0-9.]*|.*|*.|*..*)
		echo "VERSION 内容不合法: '$BASE'（应形如 7.2）" >&2
		exit 1
		;;
esac

VERSION="${VERSION:-$BASE-r$BUILD_DATE}"
case "$VERSION" in
	*-r[0-9]*-r*)
		echo "版本号含两个 -r 段，apk 会拒绝: $VERSION" >&2
		exit 1
		;;
esac

OUT="$ROOT/dist"
BUILD="$ROOT/build"
PKGROOT="$BUILD/pkgroot"
APK_MKPKG="${APK_MKPKG:-apk mkpkg}"
DRY_RUN="${DRY_RUN:-0}"

# 打包前先跑静态自检：缺文件、坏引用不要等到路由器上才发现
sh "$ROOT/scripts/check.sh"

rm -rf "$BUILD"
mkdir -p "$OUT"
rm -f "$OUT"/*.apk

mkdir -p "$PKGROOT"
for pair in "htdocs:www" "ucode:usr/share/ucode/luci" "luasrc:usr/lib/lua/luci" "root:"; do
	src="${pair%%:*}"
	dst="${pair#*:}"
	[ -d "$ROOT/$src" ] || continue
	mkdir -p "$PKGROOT/${dst:-.}"
	cp -R "$ROOT/$src/." "$PKGROOT/${dst:-.}/"
done

# 去掉误入的开发期文件
find "$PKGROOT" -name '.DS_Store' -delete 2>/dev/null || true
find "$PKGROOT" -name '*.swp' -delete 2>/dev/null || true

# apk installed-db 记录（与 buildroot 生成的格式一致）
META="$PKGROOT/lib/apk/packages/luci-theme-design"
mkdir -p "$(dirname "$META")"
(cd "$PKGROOT" && find . -type f | sed 's|^\./|/|' | grep -v '^/lib/apk/packages/' | sort) > "$META.list"
echo '/etc/config/design' > "$META.conffiles"
CONF_SHA="$(sha256sum "$PKGROOT/etc/config/design" 2>/dev/null | cut -d' ' -f1)"
[ -n "$CONF_SHA" ] || CONF_SHA="$(shasum -a 256 "$PKGROOT/etc/config/design" | cut -d' ' -f1)"
printf '/etc/config/design %s\n' "$CONF_SHA" > "$META.conffiles_static"

COUNT="$(wc -l < "$META.list" | tr -d ' ')"
SIZE="$(du -sk "$PKGROOT" | cut -f1 | tr -d ' ')"
echo "版本: $VERSION"
echo "文件: $COUNT 个，解包后约 ${SIZE} KB"

# apk mkpkg ships no install hooks by default. Official buildroot packages get
# /etc/uci-defaults applied by default_postinst at install time; without that,
# a plain `apk add` only drops the script on disk and nothing runs until the
# next reboot. Embed an explicit post-install script so the theme takes effect
# immediately. The type name must match apk-tools' schema_scripts field
# ("post-install"), and the script lives in the ADB metadata, not in the file
# list, so the package manifest is unchanged.
POSTINST="$BUILD/post-install"
cat > "$POSTINST" <<'POST_INSTALL'
#!/bin/sh
[ -f /etc/uci-defaults/30_luci-theme-design ] || exit 0
sh /etc/uci-defaults/30_luci-theme-design && rm -f /etc/uci-defaults/30_luci-theme-design
exit 0
POST_INSTALL
chmod +x "$POSTINST"
sh -n "$POSTINST"

if [ "$DRY_RUN" = "1" ]; then
	echo "DRY_RUN=1：仅校验清单，未生成 apk。清单前 10 行："
	head -10 "$META.list"
	rm -rf "$BUILD"
	rmdir "$OUT" 2>/dev/null || true
	exit 0
fi

command -v apk >/dev/null 2>&1 || {
	echo "缺少 apk-tools（apk mkpkg）。macOS 上先用 DRY_RUN=1 校验，或用 Docker 打包。" >&2
	exit 1
}

OUT_APK="$OUT/luci-theme-design-$VERSION.apk"
$APK_MKPKG \
	--files "$PKGROOT" \
	--output "$OUT_APK" \
	--script "post-install:$POSTINST" \
	--info "name:luci-theme-design" \
	--info "version:$VERSION" \
	--info "arch:noarch" \
	--info "description:Design Theme (LuCI 25.12)" \
	--info "license:Apache-2.0" \
	--info "origin:feeds/luci/themes/luci-theme-design" \
	--info "maintainer:OpenWrt LuCI community" \
	--info "url:https://github.com/Netdesk/luci-theme-design" \
	--info "depends:libc luci-base" \
	--info "provides:luci-theme-design-any"

rm -rf "$BUILD"
echo "Built: $OUT_APK"
