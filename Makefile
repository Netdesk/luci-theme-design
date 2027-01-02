#
# Design 主题（LuCI 25.12 适配版）构建入口
# Copyright (C) 2008-2015 The LuCI Team <luci@lists.subsignal.org>
# Licensed to the public under the Apache License 2.0.
#

include $(TOPDIR)/rules.mk

LUCI_TITLE:=Design Theme (LuCI 25.12)
LUCI_DEPENDS:=+luci-base

# ---------------------------------------------------------------------------
# 版本号：<主版本>.<次版本>-r<生成日期>，例如 7.2-r20270103
#   7.2 这一段只在仓库根目录的 VERSION 文件里写一份，发布时 CI 自动 +1；
#   -r<YYYYMMDD> 由 PKG_RELEASE 承载，取构建当天（中国时区）。
# 切勿把 "-r<日期>" 写进 PKG_VERSION：luci.mk 会自动追加 "-r$(PKG_RELEASE)"，
# 叠起来就是 7.2-r20270103-r20270103 这种含两个 -r 段的非法版本，
# apk（OpenWrt 25.12+）会直接拒绝：package version is invalid。
# ---------------------------------------------------------------------------
PKG_VERSION:=$(shell cat $(CURDIR)/VERSION)
PKG_RELEASE:=$(shell TZ=Asia/Shanghai date +%Y%m%d)

# ---------------------------------------------------------------------------
# 关掉 luci.mk 的 CSS 压缩，必须写在 include luci.mk 之前（luci.mk 里是
# LUCI_MINIFY_CSS?=1，先赋值才能覆盖）。
#
# 原因：固件里 CONFIG_LUCI_CSSTIDY=y 时，luci.mk 的 Package/install 会调用
#   CssTidy，对 htdocs/ 下所有 *.css 执行
#   csstidy "$src" --template=highest --remove_last_semicolon=true
# 而 CssTidy 的具体实现又由 LUCI_MINIFY_CSS 控制（luci.mk:261 起），
# 这里先赋值 0，CssTidy 就退化成一条提示、不再动 CSS。
# csstidy 1.3 对 @font-face 只保留最后一条，本主题的 4 条 @font-face
# （icomoon / design / cocon / genjyuugothic）会被压成 1 条，
# iconfont.woff2/.woff/.ttf 的引用全部丢失 —— 编进固件后左侧菜单图标、
# 折叠箭头全部消失，content:"\72" 这类 ASCII 图标位还会退化成字母（r / D / V）。
# 独立安装 release 的 .apk 不经过 csstidy，所以那个版本图标正常。
# 关掉压缩只多约 36 KB（style.css 136 KB vs 99 KB），在固件里可忽略。
# ---------------------------------------------------------------------------
LUCI_MINIFY_CSS:=0

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature
