# luci-theme-design

一个给 **OpenWrt / LuCI 25.12** 用的 Design 主题（原版 `luci-theme-design` 的适配修正版）。
纯静态资源（`noarch`），既能装现成的 `.apk`，也能直接把源码编进固件。

## 特性

- **左侧图标菜单**：图标来自 `iconfont` 字体，图标键按与语言无关的节点名映射，
  中文界面下也不会掉图标（`menu-design.js` 的 `iconKey()`）。
- **三种明暗模式**：跟随系统 / 强制浅色 / 强制深色，选择存在浏览器本地，服务端只记默认值。
- **登录页随机壁纸**：三层策略——本地自定义图库 → 在线每日壁纸（可缓存到 `/www` 供离线用）
  → 内置渐变兜底；右上角「换一张」可手动切换。
- **底部导航栏**：主页 / 代理服务（OpenClash、HomeProxy、PassWall、Nikki、SSR…）/ 网络 / 实时监控 / 管理。
- **不依赖 jQuery**：全部原生 JS，仓库里也不再带 `jquery.min.js`。

## 预览

| 界面 | 登录页 |
| --- | --- |
| ![界面](preview/25.12-fixed.jpg) | ![登录渐变](preview/login-gradient.jpg) |
| ![图标菜单](preview/25.12-menu-fixed.jpg) | ![登录壁纸](preview/login-wallpaper.jpg) |

## 目录结构

```
htdocs/luci-static/design/      # 主题静态资源：css、fonts、images、js、manifest、favicon
htdocs/luci-static/resources/   # LuCI 25.x 视图：menu-design.js（菜单渲染）、view/design/settings.js
ucode/template/themes/design/   # header.ut / footer.ut（ucode 模板，含壁纸与明暗模式逻辑）
ucode/controller/design_theme.uc# 菜单缓存刷新接口
root/etc/config/design          # 默认配置（UCI）
root/etc/uci-defaults/          # 首次安装：设为默认主题、安装每日壁纸任务
root/usr/share/luci/menu.d/     # 「系统 → Design Config」菜单
root/usr/share/rpcd/acl.d/      # 配置页权限
luasrc/i18n/                    # 中文翻译（lmo）
scripts/build-apk.sh            # 无 SDK 打 .apk
scripts/check.sh                # 静态自检（本地 + CI 都跑）
preview/                        # README 用截图（JPEG）
```

## 安装

### A. 装现成的 apk（OpenWrt 25.12+）

从 [Releases](https://github.com/Netdesk/luci-theme-design/releases) 下载后：

```sh
apk add --allow-untrusted ./luci-theme-design-<版本>-r<日期>.apk
```

未签名包必须加 `--allow-untrusted`。装完按 `Ctrl/Cmd+Shift+R` 强刷，让浏览器拉新 CSS/JS。

### B. 编进固件

```sh
git clone https://github.com/Netdesk/luci-theme-design.git package/luci-theme-design
make menuconfig      # LuCI → Themes → luci-theme-design
make package/luci-theme-design/compile V=s
```

> **别让 csstidy 压这份 CSS。** 固件里 `CONFIG_LUCI_CSSTIDY=y` 时，`luci.mk` 的
> `Package/install` 会调用 `CssTidy`，对所有 `htdocs/*.css` 执行
> `csstidy --template=highest`（是否真的执行由 `LUCI_MINIFY_CSS` 决定）；
> 而 csstidy 1.3 对 `@font-face` 只保留最后一条：
> 本主题 4 条字体定义会被压成 1 条，`iconfont.*` 失效，菜单图标与折叠箭头全没，
> `content:"\72"` 还会退化成字母 `r`。仓库里的 `Makefile` 已在 `include luci.mk`
> **之前**设好 `LUCI_MINIFY_CSS:=0`，请不要删掉；若你的 fork 改了那段，
> 也可以全局 `make LUCI_MINIFY_CSS=0`。

### C. 手动覆盖（不推荐）

把 `htdocs/luci-static/design/` 丢到路由器的 `/www/luci-static/design/`，
`root/` 与 `ucode/` 按上面的路径对应放置，然后
`uci set luci.main.mediaurlbase=/luci-static/design && uci commit luci`。

## 设置项

「系统 → Design Config」里可配（对应 `/etc/config/design`）：

| 选项 | 说明 |
| --- | --- |
| `mode` | 默认明暗模式：`normal` 跟随系统 / `light` / `dark` |
| `navbar` | 底部导航栏：`display` / `close` |
| `navbar_proxy` | 导航栏里的代理快捷方式：`auto` 或指定服务，`hide` 隐藏 |
| `wallpaper_mode` | 登录壁纸：`auto` / `local` / `bing` / `custom` / `gradient` |
| `wallpaper_url` | `custom` 模式下的图片地址（每次加载带时间戳，实现轮换） |

自己的壁纸：把 `.jpg/.jpeg/.png/.webp` 放进 `/www/luci-static/design/background/`，
`auto` / `local` 模式会自动轮换。`bing` 模式的列表由
`/usr/share/design/wallpapers.uc` 维护：每天 06:00 由 cron 刷新，并把最多 4 张图
落到同一个 `background/` 目录，重启后没有网络也有图。不想让它下载就把
`/etc/design/no-download` 建出来。

## 版本号

`<主版本>.<次版本>-r<生成日期>`，例如 `7.2-r20270103`。

- `7.2` 只写在 [`VERSION`](VERSION) 里，是**唯一出处**；
- `-r<日期>` 由 `PKG_RELEASE`（构建当天，中国时区）自动生成，不用手写；
- 手动跑一次 Actions 并勾选 `publish`，CI 把 `VERSION` 末位 +1（`7.2` → `7.3`）
  并回写提交；push 到 `main` 只构建、不递增；
- 千万别把 `-r<日期>` 写进 `PKG_VERSION`，否则 luci.mk 会再拼一次，产生双 `-r`
  的非法版本，apk 报 `package version is invalid`。

## 自检与打包

```sh
sh scripts/check.sh                 # 静态自检：版本号 / csstidy 开关 / 字体 / 引用 / 语法
DRY_RUN=1 sh scripts/build-apk.sh   # macOS 没 apk-tools 时：只校验打包清单
sh scripts/build-apk.sh             # 有 apk-tools（或 Docker）时产出 dist/*.apk
```

自检会拦住这几类「只有刷上路由器才会发现」的问题：版本号双 `-r`、
`LUCI_MINIFY_CSS` 被挪到 include 之后、`@font-face` 少于 4 条、
CSS/模板/`iconMap` 引用的文件被误删、脚本语法错误。CI 在打包前也会跑一遍。

## 许可

Apache-2.0，见 [LICENSE](LICENSE)。原主题作者：Lutty Yang、2smile；
本仓库为 LuCI 25.12 适配与问题修正版。
