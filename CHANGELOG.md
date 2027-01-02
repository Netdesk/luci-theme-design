# Changelog

版本号规则：**`<主版本>.<次版本>-r<生成日期>`**，例如 `7.2-r20270103`。

- `7.2` 这一段只有一个出处——仓库根目录的 [`VERSION`](VERSION)（内容形如 `7.2`），
  每发布一次由 CI 自动 +1；
- `-r<YYYYMMDD>` 是构建当天的日期（中国时区），由 `PKG_RELEASE` 承载；
- **不要**把 `-r<日期>` 写进 `PKG_VERSION`：`luci.mk` 会再拼一次 `-r$(PKG_RELEASE)`，
  叠成 `7.2-r20270103-r20270103` 这种双 `-r` 的非法版本，apk 直接报
  `package version is invalid`。

## 7.2

仓库重建（原仓库删除后重新建立），版本号从 `7.2` 重新开始计数。

- **修复：编进固件后左侧菜单没有图标**。固件里 `CONFIG_LUCI_CSSTIDY=y` 会让
  `luci.mk` 调 `CssTidy` 压缩 `htdocs/*.css`，而 csstidy 1.3 对 `@font-face`
  只保留最后一条，4 条字体定义被压成 1 条，
  `iconfont.*` 全部失效（`content:"\72"` 甚至退化成字母 r）。现在 `Makefile` 里
  `LUCI_MINIFY_CSS:=0` 关闭压缩，`scripts/check.sh` 会检查 `@font-face` 是否仍是 4 条。
- **修复：中文界面下图标键失效**。图标选择器按英文 `data-title` 匹配，
  `menu-design.js` 改为用与语言无关的 `child.name` 映射（`iconKey()`），
  未收录的节点回退首字母大写的节点名。
- **版本号单一出处 + 自动递增**：`VERSION` 是唯一来源，`Makefile` / `scripts/build-apk.sh` /
  工作流全部从它派生；手动发布时 CI 自动 +1 并回写，push 到 `main` 不递增。
- **精简仓库**：删除未被任何地方引用的资源——
  `js/jquery.min.js`（96 KB，主题只用原生 JS）、`js/compat.js`、
  `images/add.png`、`images/reload.png`、`images/remove.png`、
  `fonts/font.eot`、`fonts/font.svg`（`@font-face` 只用 woff/ttf/woff2/otf）；
  `preview/*.png` 转为同尺寸 JPEG（904 KB → 172 KB）。仓库体积从 1.7 MB 降到约 780 KB。
- **新增 `scripts/check.sh`**：不依赖 OpenWrt，本地与 CI 都能跑。检查版本号格式、
  `LUCI_MINIFY_CSS` 的位置、`@font-face` 条数、CSS `url()` 目标、`style.js` 的
  `iconMap` 图标、模板引用的静态文件、脚本语法、目录卫生；并在打包前自动执行。
- **打包脚本重写**：`scripts/build-apk.sh` 按 buildroot 的 install 映射
  （`htdocs→/www`、`ucode→/usr/share/ucode/luci`、`luasrc→/usr/lib/lua/luci`、`root→/`）
  收集文件，支持 `DRY_RUN=1` 在 macOS 上只校验清单，缺 `apk-tools` 时给出明确提示。
