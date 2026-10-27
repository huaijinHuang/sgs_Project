# 移动端 v5 · 2026-10-26

[下载安装包](sgs-android-mobile-v5.apk)：58,130,595 字节，版本 `0.5.0-mobile` / versionCode `5`，ARM64 / x86_64，最低 API 24，targetSdk 36。

## 本版更新

- 接续已收到的 `sgs-yunting-mobile-v4-full-source` 还原工程，保留 v4 的 960×520、四条功能带、紧凑横向座位卡、横向技能及中央响应区，通过正常 Godot 导出。
- 同步气海老祖与强制乎增长、红莲魔尊与石莲红色判定/岛、秦百胜魂压与拳剑修复，以及当前工作树全部规则、AI、存档和公开投影更新。
- 同步开发测试角色开关对实际新对局的控制，保留普通/困难档与随机、不重复的五选一。
- 同步五谷选牌/无懈层级、单锦囊“后续选否”；修正移动面板的三按钮宽度，并为气海三技能、红莲四技能调整操作带。

移动工程的 `src/rules/`、`src/ai/`、`src/data/` 和 `data/` 与本轮桌面输入逐字节相同，仅 8 个展示脚本叠加移动布局。输入指纹见 [桌面输入清单](桌面输入指纹.json)，差异见 [移动布局补丁](移动布局相对桌面补丁.patch)。独立芳菲动效预览未绑定游戏事件，本轮没有改变其待验收状态。

## 安装和存档

v4 证书 SHA-256：`9281ba193be38bcb76217342d8c2d4627904f86bb40f8d1edfbd0ddf08ae399f`；本机现有调试证书：`47014f950c9fc067f3c1f1c9152fbe9620d30ed610acef73f6c3261c6aea715b`。

证书不同，不能直接覆盖 v4。因此本版使用稳定的新包名 `org.sgsproject.yunting.mobile`，与 v4 的 `org.sgsproject.playtest` 并存。旧应用与旧存档保留；跨包存档迁移未执行。本版为本地调试签名测试包。模拟器已验证同签名 v5 覆盖安装，存档 SHA-256 安装前后相同，并能继续对局。

## 验证

- **11 组、149 用例、14,009 断言全部通过**；最终采用日志无脚本/引擎错误或未结束用例。覆盖新武将规则、秦百胜、随机五选一、测试开关、五谷/无懈、普通/困难五人八人整局及保存恢复。
- Godot GPU 真实控件：1280×720、1200×540、1200×900，五人及八人；合成鼠标输入点选红莲/气海的技能、目标、手牌、确认、选将、存档载入；校验技能带/操作带/手牌与安全区矩形。
- Android 15 / API 35 x86_64 模拟器、2340×1080 横屏、host GPU：实际安装和冷启动、五人红莲、八人气海、五选一、存档/读档、HOME 回前台、同签名覆盖保留存档、重建 APK 继续存档。最终应用日志无 `SCRIPT ERROR`、Godot `ERROR:` 或 `FATAL EXCEPTION`。
- ZIP CRC、310 个 sparsepck 资源的长度/MD5、完整索引消费、v2/v3 签名、16KB 对齐均通过；气海与红莲脚本存在；QA 截图和发行归档未混入 APK。
- 交付源码 ZIP 经正式 Windows PowerShell 5 构建入口重新导出。137 个编译脚本与 8 个数据 JSON 相同；两个场景仅编辑器自动分配的资源/节点 ID 变化，转存文本后节点、属性和脚本路径一致。APK 不保证逐字节复现。最终交付采用重建包，且再次完成安装、冷启动和继续存档验证。

[测试汇总](验证/测试汇总.json)、[最终 Android 日志](验证/final-apk-logcat.txt)、[重建等效性](验证/rebuild-equivalence.json)、[资源核验](APK资源核验.json)、[签名核验](验证/v5-signature.txt)。

未进行真机人工触摸、音效听感或穷尽挖孔/刘海设备验收。首次模拟器软件 SwiftShader 报 GLES uniform 上限，切换 host GPU 后通过；软件后端失败不能隐去。GPU 第一次沙箱缓存错误通过正常可写缓存重验。

[历史失败与诊断](验证/历史失败与诊断) 保留中间失败：无懈三个按钮越界已修复；旧红莲测试要求竖向次序，移动测试改验横向不重叠；旧气海采样辅助未匹配测试角色开关，移动测试按真实设置采样，并等待容器排版后获取触摸坐标。诊断脚本曾访问已释放控件，其错误日志同样保留；正式测试未保留该调试钩子。失败记录不计入最终通过数。

## 源码与重建

[source-mobile-v5.zip](source-mobile-v5.zip) 包含完整运行源码、资源、场景、数据、测试、工程配置及导出预设。[版本信息](版本信息.json) 记录父基线、来源、引擎和源包 SHA-256。v4 工程本身为还原源码，未冒称原作者源码，未声称与原始 v4 APK 完成逐项运行等效验收。

在本工作树运行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/build_mobile.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/preview_mobile.ps1 -Device WidePhone
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/deploy_android.ps1 -Serial emulator-5556
```

需要 Godot 4.7.2、对应 Android 模板、SDK 与 JDK。构建核对源码 ZIP 哈希，解压到新的 `.local/android/prepared/`，默认输出 `builds/android/sgs-android-mobile-v5.apk`，不会覆盖发行归档。默认安装解析 `移动端/当前基线.json` 并核对 APK 哈希。

未来从本源包接续，并通过桌面输入清单识别新增量，重新合并移动布局、验证、另建版本目录后更新指针与构建入口。PC 根工程保留的旧移动布局不能直接重新导出充当新版。v4 原 APK、原始还原工程与本版归档均保留。本轮未新建/切换分支、修改其他工作树或提交 Git。
