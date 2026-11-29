# 《三国杀·云庭》移动端 1.4

2026-11-24 · versionCode 11 · Android 7.0 及以上 · ARM64 / x86_64

[安装包](sgs-android-mobile-v1.4.apk) · [可重建源码](source-mobile-v1.4.zip) · [SHA-256](SHA256SUMS.txt)

## 本版更新

- 本次同版本覆盖更新为地主「飞扬」增加一次出杀额度。停在地主出牌阶段的旧存档读档时会刷新出牌候选。

- 新增三人斗地主场。选将时随机抽取地主或农民，地主固定为 1 号位，拥有飞扬、跋扈和强易。
- 大厅上排保留四个原有模式，斗地主入口在下排居中。斗地主卡片使用上排总宽的约 86%，高度增加，底部快捷入口下移。
- 沿用 1.3 的 Android 包名和签名。从 1.3 覆盖升级后可继续原对局。

## 验证

- 同版本覆盖验证通过。两个既有存档文件的哈希一致，原对局可继续，选将页显示「出杀次数+1」。[飞扬回归](验证/飞扬回归.txt) · [选将页](验证/emulator-feiyang-selection.png)

- 移动源码通过斗地主专项 6 个用例、169 条断言，以及契约场横屏测试 2 个用例、340 条断言。F1–F4B 共通过 297 个用例、7045 条断言。
- Android 模拟器从 1.3 覆盖安装到 1.4。旧存档校验值一致，能够继续原对局。通过触摸进入斗地主牌桌，实际完成一次强易并保存。[大厅](验证/emulator-lobby.png) · [斗地主牌桌](验证/emulator-landlord-table.png) · [升级校验](验证/emulator-upgrade.json)

本机可用 `tools/android/build_mobile.ps1` 从源码 ZIP 重建到 `builds/android/sgs-android-mobile-v1.4.apk`。
