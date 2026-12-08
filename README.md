# HiSH 终端键盘（HarmonyOS NEXT 自定义输入法）

为华为平板（MatePad Mini，HarmonyOS NEXT）上的终端 App **HiSH**（`app.hackeris.hish`，Alpine Linux UML）定制的输入法，面向 **tmux** + **agy** 工作流：**终端控制键 + 可切换快捷组 + 按住语音输入**，去掉了普通字母/数字打字键，把屏幕空间留给终端。

## 功能布局

- **快捷组切换行（Row 0 & Row 1）**：
  - `窗口`：`+窗口`（`` `c ``）、`上一个`（`` `p ``）、`下一个`（`` `n ``）、`上一次`（`` `l ``）、`列表`（`` `w ``，用方向键选）、`改名`（`` `, ``，用 ABC 打名字）、`关窗口`（`` `& ``，用 ABC 的 y 确认）
  - `窗格`：`左右分`（`` `% ``）、`上下分`（`` `" ``）、`换窗格`（`` `o ``）、`放大`（`` `z ``）、`换布局`（`` `空格 ``）、`粘贴`（`` `] ``，粘贴拖选复制的内容）、`关闭`（`` `x ``，用 ABC 的 y 确认）。翻历史不用键：在键盘上滑动即可。
  - `命令`：`ls -la`、`cd ..`、`cd ~`、`git status`、`git diff`、`clear`（自动带回车）
  - `agy`：`/model`、`/compact`、`/diff`、`/clear`、`/resume`、`/usage`（自动带回车）
  - `Ctrl`：`^C`、`^D`、`^L`、`^R`、`^Z`、`^A`、`^E`、`^U`、`^O`、`^J`
  - `符号`：`` ` ``、`<`、`>`、`$`、`&`、`*`、`;`、`'`、`"`、`\`
- **常驻终端键（Row 2）**：`^C`、`Esc`、`Tab`、`S-Tab`、`|`、`~`、`/`、`-`、`PgUp`、`PgDn`
- **底部主操作行（Row 3）**：方向键（`← ↑ ↓ →`）+ 超大 **`按住说话`** 语音输入按钮（基于 `@kit.CoreSpeechKit` 离线语音识别，松开自动上屏）+ `⌫` 退格 + `⏎` 回车
- **收起 / 展开**：点工具条上的 `收起` 折叠为单行（保留 `︿` 展开、`按住说话`、`^C`、`Esc`、回车、`﹀` 隐藏），大幅释放终端可视高度；点工具条最右的 `﹀` 完全收起输入法面板。
- **悬浮 / 停靠**：默认以悬浮窗（`PanelFlag.FLG_FLOATING`）显示，不挤压终端画面；按住顶部中间的拖动条可任意拖动位置，点左上角圆形按钮（`停靠到底部` / `悬浮`）切换底部停靠与悬浮模式。
- **切换输入法**：底部行最左的地球键（图标 `sys.symbol.worldclock`，和系统键盘的地球键同一位置、同一图标），按包名顺序循环切到下一个已启用的输入法（`inputMethod.switchInputMethod`，当前输入法调用无需权限）。收起成一行时先点 `︿` 展开。
- **字母键盘**：标签行的 `ABC` 把下面四行换成 QWERTY（q–p / a–l / ⇧ z–m ⌫ / 🌐 按住说话 空格 ⏎），用来回答 y/n 之类；`⇧` 只对下一个字母大写。点任一分组标签（窗口、命令……）切回命令键。
- **收起成一行 / 悬浮 / 停靠**：标签行右侧是 `⌄`（收起成一行）和悬浮 / 停靠切换图标；一行状态：`︿ | ^C | Esc | 按住说话 | ⌫ | ⏎`，点 `︿` 展开。停靠时没有顶栏（省高度）；悬浮时只留一条 24vp 的拖动条。
- **手指滑动翻页**：在键盘面板上上下滑动即可滚动终端（手指下滑看更早的输出）。HiSH 不把屏幕上的滑动传给终端，所以由键盘发送 SGR 鼠标滚轮序列（`ESC[<64;1;1M` / `ESC[<65;1;1M`），tmux（`mouse on`）收到后进入翻页模式，滚回底部自动退出；每滑 30vp 发一次滚轮（tmux 每次滚 5 行）。点按键不受影响（移动超过 10vp 才算滑动）。滑动时有反馈：每滚一格轻震一下（`haptic.clock.timer`，强度 40/100，像滚轮的刻度；需要 `ohos.permission.VIBRATE`），键盘上盖一层半透明遮罩，显示方向和行数（「向上翻 15 行」），松手消失。`按住说话` 要按住不动 250ms 才开始录音，先移动就算滑动，所以从底部那行往上滑也能翻页。翻上去以后按任何键，先自动滚回底部退出翻页模式，再送出按键。
- **HiSH 的输入框会累积文本**：HiSH 用 xterm.js，它不直接用输入法给的文本，而是在 `setTimeout(0)` 里对隐藏 textarea 做 `newValue.replace(oldValue, '')` 取差；这个 textarea 只在失焦或收到真正的回车 / Ctrl-C 按键时才清空，输入法插入的文本会一直堆着。后果：① 两次插入挨得太近会并成一次差分、后一次发两遍——所以所有 `InputClient` 调用排队、间隔 30ms；② 一旦插入落到输入框中间（华为输入法用过之后会出现），xterm 把整个输入框重发一遍，之前所有按键和滚轮全部重放（实测：4159 字节、314 个滚轮事件每按一键重发一次，tmux 在 VM 上要啃好几分钟，整台 VM 卡住）。输入法改不了 HiSH 的光标（`selectByRange` 在 ArkWeb 里无效），所以让输入框保持小：滑动每 50ms 最多发一次、一次最多 4 个滚轮事件；回车用 `sendKeyFunction` 发真正的回车键，xterm 收到后清空输入框。
- **外观**：照系统（华为）键盘实测（密度 2.375）：浅灰面板、白色字符键、灰色功能键（退格、回车、展开/隐藏），悬浮时键高 43vp、行距 13vp（停靠在底部时更紧凑：键高 38vp、行距 8vp、无顶栏，整体 238vp，最初 334vp）、圆角 5vp、底部 1vp 阴影、列距 5vp；顶部图标用系统 HM Symbol（`sys.symbol.*`）。

## 关键实测结论（HiSH 原始字节通路）

在 HiSH 中运行 `cat -v` 对三条官方 API 路径逐一实测（MatePad Mini, HarmonyOS API 26）：

| 路径 | 实测 API | `cat -v` 实测结果 | 结论 |
|---|---|---|---|
| **1. `insertText`** | `inputClient.insertText(str)` | `\x03` → `^C`（直接发送 SIGINT 终止 `cat -v`）；`\x1b` → `^[`；`\t` → TAB；`\x1b[A` → `^[[A`；`\x1b[Z` → `^[[Z`；`\x1b[5~` → 被 tmux `PPage` 拦截；`\x1b[6~` → `^[[6~`；`\x0c` → `^L`；`\r` → 回车 | **全通，无需特殊权限**，HiSH 原样透传控制字节与 CSI 转义序列到 PTY |
| **2. `sendKeyFunction` / `moveCursor` / `deleteForward`** | `sendKeyFunction(1)`、`moveCursor(1..4)`、`deleteForward(1)`、`deleteBackward(1)` | `sendKeyFunction(1)` → 回车；`moveCursor(1..4)` → `^[[A` `^[[B` `^[[D` `^[[C`；`deleteForward(1)` → 退格删前字符；`deleteBackward(1)` → `^[[3~` | **全部可用**（但 `sendKeyFunction` 仅支持确认键，无法发 Ctrl/Esc/Tab） |
| **3. `sendKeyEvent` 类 API** | `inputEventClient.createKeyboardController()` | 运行时报错 `ERR 801: Capability not supported.`（编译期也提示不支持 phone/tablet 且需 `ohos.permission.CONTROL_DEVICE`） | **平板不可用** |

## 构建与签名

依赖 Mac 上已安装的 DevEco Studio SDK（无需额外第三方依赖）。

1. 如需使用独立 `bundleName`（例如 `com.sunfmin.hishime`），先在 DevEco Studio 打开本工程 → **File → Project Structure → Signing Configs**，勾选 **Automatically generate signature** 生成对应调试签名配置（当前 `build-profile.json5` 复用本机已签名的调试配置）。
2. 命令行构建并签名 HAP：

```bash
export DEVECO_SDK_HOME=~/Applications/DevEco-Studio.app/Contents/sdk
export PATH=~/Applications/DevEco-Studio.app/Contents/tools/node/bin:~/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin:$PATH
hvigorw assembleHap --no-daemon
```

产物位于 `entry/build/default/outputs/default/entry-default-signed.hap`。

## 安装与启用

```bash
HDC=~/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc

# 1. 安装 HAP
$HDC install -r entry/build/default/outputs/default/entry-default-signed.hap

# 2. 启用并切换为当前输入法（将 bundleName 替换为 AppScope/app.json5 中的值）
$HDC shell ime -e com.sunfmin.gpuprobe -f
$HDC shell ime -s com.sunfmin.gpuprobe
```

也可以在平板上手动启用：**系统设置 → 系统 → 语言和输入法 → 输入法**，开启并切换为「HiSH 终端键盘」。

### 麦克风权限（语音输入）

首次使用「按住说话」前，打开桌面上的 **HiSH 键盘** 应用（或执行 `$HDC shell aa start -a EntryAbility -b com.sunfmin.gpuprobe`），在弹窗中点击**允许**授予麦克风权限即可。
