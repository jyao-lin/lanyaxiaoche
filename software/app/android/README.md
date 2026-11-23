# Android 遥控端（Java · 最小可用版）

> **为什么有这个目录：** `car_rc.aia` 需要 App Inventor 在线 Build 才能出 APK；
> 这份是**原生 Android 工程**，在任意一台装了 Android Studio 的电脑上打开就能出 APK，
> 而且 `software/` 里有真正的源代码，交付更硬。

---

## 功能

| 功能 | 说明 |
|---|---|
| 选设备 / 连接 | 读取系统已配对的蓝牙设备，选 HC-05 连接（经典蓝牙 SPP） |
| 五个方向键 | ↑前进 `F`、↓后退 `B`、←左转 `L`、→右转 `R`、■停止 `S` |
| 状态显示 | 未连接 / 连接中 / 已连接 / 连接失败（带原因） |
| 指令日志 | 屏幕下方显示最近 6 条已发送指令（课程验收要求项） |
| 断开处理 | 发送失败自动置为断开，避免"以为在控制其实已掉线" |

协议：**单字符，不需要换行**（固件 `link.cpp` 已支持）。

---

## 怎么出 APK（两条路）

### 路线 A：Android Studio（推荐，一次配好长期可用）

1. 浏览器下载安装 **Android Studio**（约 1 GB，装的时候让它自动装 SDK）
2. `File → Open` → 选择 `software/app/android` 这个文件夹 → 等 Gradle Sync 完成
3. 手机开「开发者选项 → USB 调试」→ 插数据线 → 右上角选你的手机 → 点 ▶ Run
4. 要 APK 文件：`Build → Build Bundle(s)/APK(s) → Build APK(s)`
   产物在 `app/build/outputs/apk/debug/app-debug.apk`

> 首次 Sync 会联网下载 SDK 组件（几百 MB），**这一步必须在能联网的电脑上做**。

### 路线 B：课程机房 / 同学电脑

把 `software/app/android` 整个文件夹拷过去，同样的步骤。工程没有任何第三方依赖，构建失败的概率很低。

---

## 工程结构

```
software/app/android/
├── settings.gradle
├── build.gradle                     ← AGP 8.1.4
└── app/
    ├── build.gradle                 ← minSdk 23 / targetSdk 34，无第三方依赖
    └── src/main/
        ├── AndroidManifest.xml      ← 蓝牙权限（含 Android 12+ 运行时权限）
        └── java/ai/solo/bluecar/
            └── MainActivity.java    ← 全部界面与蓝牙逻辑（约 240 行）
```

**界面全部用代码构建，没有 res 布局**——这是刻意的：少一堆 XML 就少一堆构建报错。

---

## 常见问题

| 现象 | 原因 | 解决 |
|---|---|---|
| 设备列表是空的 | 没在系统设置里配对 | 先配对 HC-05（PIN 1234/0000） |
| 连接失败 `read failed, socket might closed` | 经典问题：RFCOMM 通道号不对 | 见下方"连接失败兜底" |
| 连上但车不动 | 发的是单字符，固件版本旧 | 确认烧的是最新 `link.cpp` |
| Android 12+ 连不上 | 没给运行时权限 | 首次启动点"允许" |
| Build 报 SDK 未找到 | Android Studio 没装 SDK | `Tools → SDK Manager` 装 Android 14 (API 34) |

### 连接失败兜底

部分 HC-05 模块对 `createRfcommSocketToServiceRecord` 不响应，可改用反射打开通道 1：

```java
// 在 connect() 里替换 createRfcommSocketToServiceRecord 那一行
Method m = device.getClass().getMethod("createRfcommSocket", int.class);
socket = (BluetoothSocket) m.invoke(device, 1);
```

---

## 验收对照（课程《备课方案》前端要求）

- [x] 可安装 APK（构建产物）
- [x] 连接状态显示
- [x] 五个基础控制动作
- [x] 松手停止 → **本 App 用独立"停止"大按钮 + 每次点按即发指令**；
      若要做"松手即停"，把方向键改成 `OnTouchListener` 的 `ACTION_DOWN/UP` 分别发方向与 `S`
- [x] 指令日志
