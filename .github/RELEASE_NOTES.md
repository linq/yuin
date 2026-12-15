Yuin · 余音 — a native macOS music player.

## What's new in 0.2.2

- **Eliminated playlist load jump**: Keep `TracksView` and `CollectionScrollHeader` mounted continuously from loading through track arrival, configure the supplementary header and table column geometry synchronously on initial layout, preserve the pinned column-header inset for keyboard navigation, and stabilize the header subtitle row height so opening online playlists and charts no longer flashes or jumps once songs load.
- **Minimal borderless Menu Bar panel**: Replaced `NSPopover` with a frameless native-vibrancy floating panel (`NSVisualEffectView` `.underWindowBackground` + continuous squircle `maskImage`, no arrow or hard outer border), removing the nested hero card and heavy pills in favor of a compact 62pt cover, plain transport icons, 4pt warm-gold sliders, and a quiet hover footer.
- **Simplified floating Mini Player**: Restyled the floating Mini Player (`316 × 148` compact / `316 × 380` expanded) on the same borderless translucent vibrancy shell with a stretchable 9-slice continuous mask, marquee-scrolling overflowing titles, clickable remaining/total time readout, monochrome 5-button transport bar, hover-revealed close and drawer/pin controls, and seamless Lyrics/Queue drawers.

## 本次更新

- **修复打开歌单/排行榜在歌曲加载完成时的跳动问题**：加载中与加载完成保持同一个 `TracksView` 与 `CollectionScrollHeader` 挂载，首帧同步完成头部挂载与列表列宽配置并保持副标题行高稳定，消除歌曲到达时的闪跳与封面重载。
- **精简状态栏播放面板**：由 `NSPopover` 改为无尖角、无外描边的原生毛玻璃浮动面板（`.underWindowBackground` + 连续圆角 `maskImage`），移除顶部状态栏、内嵌红棕卡片与厚胶囊控件，采用左 62pt 封面、纯图标播控、4pt 暖金细进度/音量条与透明悬停底栏。
- **简化悬浮迷你播放器**：改为同款无边框毛玻璃浮窗（紧凑 `316 × 148` / 展开 `316 × 380`，9-slice 连续圆角缩放），默认展示 3 行极简播放控制（超长歌名羽化跑马灯、可切换剩余/总时长、居中 5 键控制），关闭/歌词/队列/置顶/回主窗口按钮仅悬停浮现，展开抽屉无缝承接在同一毛玻璃面上。

## Download

- Universal app for Apple Silicon (arm64) and Intel (x86_64), requiring macOS 14 or later.
- Open the `.dmg` and drag `Yuin.app` to Applications, or extract the `.zip`.
- Use the `.sha256` file to verify your download.

This development release uses ad-hoc signing and is not Developer ID signed or notarized. macOS Gatekeeper may restrict the first launch. Third-party music sources are not bundled.
