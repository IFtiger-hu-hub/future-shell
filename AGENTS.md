# AGENTS.md

## Shift Left 防错原则

每当用户纠正错误或主动发现问题时，不要仅仅修复当前问题，必须同步分析错误产生的根本原因，并将纠错机制前置到工作流程中，按以下优先级建立长期生效、重复执行且可验证的防错机制（避免过度工程化）：

1. **架构设计、数据结构与类型约束优先**：从根源上让同类错误无法表示或无法发生（例如：单一状态源替代多布尔状态机、队列替代单槽覆盖、静态几何替代动态绑定环、常驻 helper RPC 替代高频子进程 fork）。
2. **自动化测试、静态检查与前置校验其次**：在交付/打包前用自动化命令拦截问题（例如：Python `py_compile`、实机/无头启动冒烟校验）。
3. **经验沉淀至 `AGENTS.md` 或 Skill**：仅对无法完全通过类型与工具拦截的工程约束，精炼沉淀为可执行规则，避免同类问题再次复现。

---

## Future Shell 项目前置校验与约束

### 1. 本机运行环境与安装命令（openSUSE Tumbleweed）
- 本机发行版为 **openSUSE Tumbleweed**，包管理器为 **`zypper`**（本机无 `dnf`）。
- 安装/升级打包好的 RPM 必须给出 `zypper` 命令（严禁胡乱给 `dnf`）：
  ```bash
  sudo zypper --no-refresh install --allow-unsigned-rpm ./dist/future-shell-1.0.0-<release>.noarch.rpm
  ```
- 服务以用户态 systemd 运行：`systemctl --user status future-shell.service`，实际运行目录为 `/usr/share/future-shell`。

### 2. 打包与交付前强制冒烟校验
修改 QML 或 Python helper 后，执行 `./scripts/build-rpm.sh` 前必须先通过以下前置检查，确认 `Configuration Loaded` 且无新增 QML 错误/告警：

```bash
python3 -m py_compile shared/helper/*.py
timeout 4 /usr/bin/dux-qt-runtime -n -p . >/tmp/fs-smoke.log 2>&1 || true
grep -q "Configuration Loaded" /tmp/fs-smoke.log
```

### 3. 已沉淀的防错红线
- **禁止重复声明同级信号处理器**：在大型 QML 文件（如 `FolderStack.qml`、`Dock.qml`）新增 `Component.onCompleted` / `Component.onDestruction` / `on*Changed` 前，先全文件搜索确认无重复定义，避免 `Property value set multiple times` 导致整个 shell 启动失败。
- **跨单例与 C++ 属性引用前必须核对真实定义**：引用 `ThemeState.*`、`WidgetService.*` 或运行时 C++ 属性（如 `UPowerDevice`）前，必须 `grep` 核对属性名与单位（例如 `energyCapacity` 是 Wh 而非百分比，`healthPercentage` 才是健康度；`popupAnchorRim` 而非 `anchorRimCoord`），避免 QML/JS 对 `undefined > 0` 静默求值为 `false` 导致功能静默失效。
- **禁止在绑定中制造布局环**：计算屏幕区域（如 `dockScreenRect`）时只依赖静态尺寸与屏幕几何，不得读取受 `revealed` / `dodged` 驱动的动态动画坐标。
- **Wayland `PanelWindow` 禁止依赖动态增长 `implicitHeight` 容纳新增项**：对于通知 Toast 等数量动态增长的浮层窗口，应固定锚定满屏高度（`top + bottom`）并配合精确 `mask: Region` 穿透空白区域，避免 compositor 缓冲区未及时扩容导致后续卡片被硬截断。
- **Wayland `PanelWindow` 的 `mask: Region` 禁止出现全 `0×0` 空态**：空闲或异步数据尚未加载完成时，必须保留至少一个 `1×1` 角落子 `Region`，避免从空 mask 切换到非空 mask 时触发 Quickshell `Qt::WindowTransparentForInput` 窗口销毁/重建导致图层在 KWin 中消失。
- **桌面自由定位组件必须响应屏幕缩放与视口安全边界夹紧**：持久化自由坐标（如 `desktop-widgets.json`）必须记录参考屏幕逻辑尺寸 `refW / refH`，在屏幕缩放比例/分辨率改变时按可用跨度比例重映射，并在渲染层与输入 `Region` 层统一对 `[minMargin, canvasSpan - itemSpan - barClearance]` 执行硬性夹紧，防止高缩放或大倍率下组件溢出屏幕或被常驻 Dock/Tray 遮挡。
- **Hover 浮层收回与 `dodge-active` 状态机约束**：
  - 带开启保护窗口（grace window）的单次关闭定时器（如 `hoverCloseTimer`）在保护期内触发时**严禁直接 `return` 丢弃关闭事件**，必须按剩余保护时长重新 `restart()` 调度，避免快速划过分组/文件夹图标时浮层永久滞留。
  - Hover 状态必须绑定到单一声明式 `HoverHandler.hovered`（禁止子项单向赋值 `overIcons = true`），对常驻缓存（warm-cache）的 OSD/浮层必须在 `isOpen == false` 时强制复位 hover 标志。
  - `dodge-active` 避让逻辑必须记录最近活动窗口的不可变 `WinIdList` 作为兜底：当 `PopupOverlay` / `DockOverlay` 抢占 `WlrKeyboardFocus` 后关闭导致 KWin 暂未恢复任何活动窗口（`!hasAnyActiveWindow()`）时，仍可凭最近活动窗口 ID 正常触发托盘与 Dock 自动收回。
  - `wl-paste --primary --watch` 启动首帧会重放历史选区缓冲，监听服务必须跳过首帧 `_seeded` 初始化，避免服务重启后无故弹出悬浮选区胶囊。
- **渲染与显存约束（`//@ pragma RenderControl`）**：
  - `dux-qt-runtime` 启用 `//@ pragma RenderControl` 时，**严禁设置 `QSG_TRANSIENT_IMAGES=1`**（它会丢弃位图的 CPU 侧 `QImage` 缓冲，一旦副屏或休眠唤醒触发 `Graphics device lost - rebuilding the scene`，所有 Dock/Tray 位图图标会无法重传而变成实心黑/灰方块）。
  - `dux-qt-runtime` 启用 `//@ pragma RenderControl` 时，已映射（`visible: true`）的 `PanelWindow` 动态修改 `implicitWidth` / `implicitHeight` 会让 KWin 扩容 Wayland 表面，但 `QQuickWindow.width/height` 与 `contentItem` 不会同步更新，导致右侧/底侧 `inverted` 贴边面板与屏幕边缘错位且热区偏移；跨轴条带尺寸应使用覆盖全缩放范围的常量（如 `TrayBar.barStripSpan >= 144`），延迟首次映射至配置与显示器探测就绪，并对运行时几何失配（`|width - implicitWidth| > 1`）执行单帧 `_remapping` 重映射自愈。
  - 固定小尺寸图标禁用 `mipmap: true`（避免 `QSGPlainTexture` 告警与额外显存），统一使用 `smooth: true` + `asynchronous: true` + 合理 `sourceSize`。
  - `Shape (CurveRenderer)` 仅在激活/动画态按需 `Loader` 加载，禁止在列表中常驻大量隐藏 `Shape` 节点。
  - `StackView.push` 传入 `Component` 与属性对象，禁止 `push(comp.createObject(null, ...))` 造成子菜单内存泄漏。
  - Qt6 QML `Text.font.pixelSize` 严格为 `int`（严禁写 `10.5` / `9.5` 等浮点数，否则触发 `Invalid property assignment: int expected` 导致组件 `Loader` 失败；若用 `ThemeState.sf()` 则内部已 `Math.round`）；`Canvas` (`Context2D`) 绘制圆角矩形必须调用 `ctx.roundedRect(x, y, w, h, rx, ry)`（非浏览器 HTML5 的 `ctx.roundRect`）。
  - QtQuick `Rectangle { radius: R; clip: true }` 仅按轴对齐包围盒（直角矩形）裁剪，**不会裁剪圆角区域**；严禁在圆角卡片宿主（如 `WidgetHost` 的 `tileCard`）内部铺设无 `radius` 的 `Rectangle { anchors.fill: parent }`。需要整卡变色时统一通过宿主的 `hasCustomBg` + `customBgColor`（或同步绑定 `tileRadius`）染色，避免直角溢出与额外 `MultiEffect` FBO 开销。
- **进程与系统集成约束**：
  - 调用 `nmcli` 等系统命令必须使用 `LC_ALL=C.UTF-8`（禁止 `LC_ALL=C` 破坏中文 SSID）。
  - 常驻子进程监控必须使用 `exec` 或注册 `SIGTERM`/`SIGINT` 清理并回收子进程，防止重启残留孤儿/僵尸进程。
  - 高频系统交互（如亮度调节、剪贴板）优先走常驻 `shared/helper/shell-helper.py` D-Bus / JSON-RPC，避免高频 fork。
