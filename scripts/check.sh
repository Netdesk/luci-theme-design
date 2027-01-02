#!/bin/sh
# 仓库静态自检：不依赖 OpenWrt / apk-tools，macOS 与 Linux 都能直接跑。
#   sh scripts/check.sh
# 本地与 CI 出货前都会跑一遍，专门拦这几类「只有刷上路由器才会暴露」的问题：
#   - 版本号写成 7.2-r20270103（luci.mk 会再拼一次 -r，apk 直接拒绝）
#   - Makefile 忘了关 csstidy（固件里 @font-face 被压掉，菜单无图标）
#   - CSS / 模板 / JS 引用的文件被误删
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CSS_DIR="$ROOT/htdocs/luci-static/design/css"
IMG_DIR="$ROOT/htdocs/luci-static/design/images"
TPL_DIR="$ROOT/ucode/template/themes/design"
JS="$ROOT/htdocs/luci-static/design/js/style.js"
TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT

FAIL=0
WARN=0
ok()   { printf '  ok    %s\n' "$1"; }
bad()  { printf '  FAIL  %s\n' "$1"; FAIL=$((FAIL + 1)); }
warn() { printf '  warn  %s\n' "$1"; WARN=$((WARN + 1)); }

echo "== 1. 版本号 =="
BASE="$(tr -d '[:space:]' < "$ROOT/VERSION" 2>/dev/null || true)"
case "$BASE" in
	''|*[!0-9.]*|.*|*.|*..*) bad "VERSION 内容不合法: '$BASE'（应形如 7.2）" ;;
	*) ok "VERSION = ${BASE}（包版本将是 ${BASE}-r<生成日期>）" ;;
esac

echo "== 2. Makefile =="
MK="$ROOT/Makefile"
MIN_LINE="$(grep -n '^LUCI_MINIFY_CSS:=0' "$MK" 2>/dev/null | cut -d: -f1 | head -1)"
INC_LINE="$(grep -n 'include \$(TOPDIR)/feeds/luci/luci.mk' "$MK" 2>/dev/null | cut -d: -f1 | head -1)"
if [ -z "$MIN_LINE" ]; then
	bad "缺少 LUCI_MINIFY_CSS:=0（固件里 csstidy 会压掉 @font-face，菜单无图标）"
elif [ -z "$INC_LINE" ] || [ "$MIN_LINE" -gt "$INC_LINE" ]; then
	bad "LUCI_MINIFY_CSS:=0 必须写在 include luci.mk 之前（现在第 $MIN_LINE 行，include 在第 ${INC_LINE:-?} 行）"
else
	ok "LUCI_MINIFY_CSS:=0 位于 include 之前（第 $MIN_LINE 行）"
fi
grep -q 'PKG_VERSION:=$(shell cat $(CURDIR)/VERSION)' "$MK" \
	&& ok "PKG_VERSION 取自 VERSION 文件" || bad "PKG_VERSION 未取自 VERSION 文件"
grep -q 'PKG_RELEASE:=$(shell TZ=Asia/Shanghai date +%Y%m%d)' "$MK" \
	&& ok "PKG_RELEASE 为构建当天日期" || bad "PKG_RELEASE 未按日期生成"

echo "== 3. CSS 字体与 url() 引用 =="
STYLE="$CSS_DIR/style.css"
if [ -f "$STYLE" ]; then
	FF="$(grep -o '@font-face' "$STYLE" | wc -l | tr -d ' ')"
	[ "$FF" = "4" ] && ok "@font-face 共 4 条" || bad "@font-face 应为 4 条，实际 ${FF}（被压过？）"
	grep -q 'fonts/iconfont' "$STYLE" && ok "iconfont 引用存在" || bad "style.css 里找不到 iconfont 引用"
else
	bad "缺少 css/style.css"
fi

: > "$TMPD/cssrefs"
for css in "$CSS_DIR"/*.css; do
	[ -f "$css" ] || continue
	# 去掉 /* ... */ 注释后再找 url()，注释里的示例引用不算
	sed 's|/\*[^*]*\*/||g' "$css" > "$TMPD/plain.css"
	grep -o 'url([^)]*)' "$TMPD/plain.css" 2>/dev/null \
		| sed 's/^url(//; s/)$//; s/["'"'"']//g' \
		| while read -r ref; do
			case "$ref" in
				''|data:*|http:*|https:*|/*) continue ;;
			esac
			[ -f "$(dirname "$css")/$ref" ] || echo "$(basename "$css") -> $ref" >> "$TMPD/cssrefs"
		done
done
if [ -s "$TMPD/cssrefs" ]; then
	while read -r line; do bad "CSS 引用的文件不存在: $line"; done < "$TMPD/cssrefs"
else
	ok "CSS 内所有 url() 目标都存在"
fi

echo "== 4. style.js 动态图标映射 =="
DYNAMIC=""
if [ -f "$JS" ]; then
	grep -o 'iconMap={[^}]*}' "$JS" > "$TMPD/maps" 2>/dev/null || true
	if [ -s "$TMPD/maps" ]; then
		while read -r block; do
			printf '%s\n' "$block" | tr ',' '\n' | sed -n "s/.*':'\([^']*\)'.*/\1/p"
		done < "$TMPD/maps" | sort -u > "$TMPD/dynamic"
		DYNAMIC="$(tr '\n' ' ' < "$TMPD/dynamic")"
		miss=0
		while read -r key; do
			[ -z "$key" ] && continue
			if [ -f "$IMG_DIR/$key.png" ]; then :; else bad "iconMap 指向的图标缺失: images/$key.png"; miss=1; fi
		done < "$TMPD/dynamic"
		[ "$miss" = 0 ] && ok "iconMap 里 $(wc -l < "$TMPD/dynamic" | tr -d ' ') 个图标全部存在"
	else
		warn "style.js 里没有 iconMap，跳过动态图标检查"
	fi
else
	bad "缺少 js/style.js"
fi

echo "== 5. 模板引用的静态文件 =="
: > "$TMPD/tplrefs"
for tpl in "$TPL_DIR"/*.ut; do
	[ -f "$tpl" ] || continue
	grep -o '{{ *media *}}/[A-Za-z0-9._/-]*' "$tpl" 2>/dev/null \
		| sed 's/^.*}}//; s|^/||' | grep -v '/$' | sort -u \
		| while read -r rel; do
			[ -f "$ROOT/htdocs/luci-static/design/$rel" ] || echo "$(basename "$tpl") -> $rel" >> "$TMPD/tplrefs"
		done
done
if [ -s "$TMPD/tplrefs" ]; then
	while read -r line; do bad "模板引用的文件不存在: $line"; done < "$TMPD/tplrefs"
else
	ok "模板引用的 css / js / 图片都存在"
fi

echo "== 6. 未被引用的静态文件（仅提示）=="
# 只看 design 自己的资源目录；resources/ 下是 LuCI 视图，按模块路径加载，不参与此检查
find "$ROOT/htdocs/luci-static/design/images" "$ROOT/htdocs/luci-static/design/fonts" \
     "$ROOT/htdocs/luci-static/design/js" "$ROOT/htdocs/luci-static/design/css" -type f 2>/dev/null \
	| while read -r f; do
		base="$(basename "$f")"
		stem="$(basename "$f" | sed 's/\.[a-zA-Z0-9]*$//')"
		printf '%s\n' "$DYNAMIC" | grep -qw "$stem" && continue
		grep -rqF "$base" "$ROOT/htdocs" "$ROOT/ucode" "$ROOT/root" "$ROOT/luasrc" "$ROOT/README.md" 2>/dev/null || echo "$base"
	done | sort > "$TMPD/orphan"
ORPHANS="$(wc -l < "$TMPD/orphan" | tr -d ' ')"
if [ "$ORPHANS" -gt 0 ]; then
	warn "$ORPHANS 个文件没被任何地方引用：$(tr '\n' ' ' < "$TMPD/orphan")"
else
	ok "没有孤立文件"
fi

echo "== 7. 脚本语法 =="
for sh_file in "$ROOT"/scripts/*.sh "$ROOT/root/etc/uci-defaults/"*; do
	[ -f "$sh_file" ] || continue
	if sh -n "$sh_file" 2>/dev/null; then ok "$(basename "$sh_file")"; else bad "$(basename "$sh_file") 语法错误"; fi
done

echo "== 8. 目录卫生 =="
if find "$ROOT" \( -name '.DS_Store' -o -name '*.swp' \) -print 2>/dev/null | grep -q .; then
	warn "存在 macOS / 编辑器残留文件（.DS_Store / *.swp）"
else
	ok "无 .DS_Store / *.swp 残留"
fi
# 空目录不算残留（打包脚本会先建 dist/ 再判 DRY_RUN）
if find "$ROOT" -maxdepth 1 -name '*.apk' | grep -q . \
	|| { [ -d "$ROOT/build" ] && [ -n "$(ls -A "$ROOT/build" 2>/dev/null)" ]; } \
	|| { [ -d "$ROOT/dist" ] && [ -n "$(ls -A "$ROOT/dist" 2>/dev/null)" ]; }; then
	warn "存在 build/ dist/ 或 *.apk 构建残留"
else
	ok "无构建残留"
fi

echo
if [ "$FAIL" -gt 0 ]; then
	printf '自检失败：%s 项错误，%s 项提示\n' "$FAIL" "$WARN"
	exit 1
fi
printf '自检通过（%s 项提示）\n' "$WARN"
