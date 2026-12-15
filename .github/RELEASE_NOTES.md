Yuin · 余音 — a native macOS music player.

## What's new in 0.2.1

- **Fixed Mini Player crash on macOS 27 / HiDPI displays**: Decoupled `NSHostingView` from direct `NSPanel` window size-extrema constraints (`sizingOptions = []` inside a plain `NSView` container) and replaced synchronous `setFrame(animate: true)` with non-blocking `NSAnimationContext` resizing to eliminate `_postWindowNeedsUpdateConstraints` display-cycle crashes when opening or resizing the Mini Player and Menu Bar popover.

## 本次更新

- **修复迷你播放器在 macOS 27 / 4K 高分屏下打开崩溃的问题**：将 `NSHostingView` 包裹在普通 `NSView` 容器并关闭窗口极值约束自动回写（`sizingOptions = []`），同步为菜单栏 `NSHostingController` 应用相同防护，并将抽屉缩放改为非阻塞 `NSAnimationContext` 动画，彻底消除 `_postWindowNeedsUpdateConstraints` 重入崩溃。

## Download

- Universal app for Apple Silicon (arm64) and Intel (x86_64), requiring macOS 14 or later.
- Open the `.dmg` and drag `Yuin.app` to Applications, or extract the `.zip`.
- Use the `.sha256` file to verify your download.

This development release uses ad-hoc signing and is not Developer ID signed or notarized. macOS Gatekeeper may restrict the first launch. Third-party music sources are not bundled.
