# 12 · 手机 App 搭建单（MIT App Inventor · 逐块对照）

> 目标：**40 分钟内做出一个能连车、能开、能停、能看电压和丢包率、能一键脱困的 App。**
> 前置：车已经能被"蓝牙串口助手"控制（发 `F` 车就走，发 `S` 就停）。**没验证过这一步，先别做 App。**

---

## 0. 为什么用 App Inventor（而不是 Flutter）

| | App Inventor | Flutter |
|---|---|---|
| 上手时间 | **1–2 小时**（拖积木） | 3–5 天（Dart + Android 环境） |
| 经典蓝牙 SPP | 内置 `BluetoothClient`，直接可用 | 要装第三方插件，配置麻烦 |
| 出错排查 | 视觉化，一眼看到哪块没连上 | 要读日志 |
| 适合 13 天工期 | ✅ | ❌ |

课程里写的 Flutter 是"拓展/项目阶段"内容，**比赛不要求**。

---

## 1. 设计器（Designer）：组件树照这个搭

在左侧 Palette 里拖，右侧 Components 里改名。**名字必须一字不差**，后面的积木要用到。

| 组件类型 | 命名 | 关键属性 |
|---|---|---|
| **Screen1** | — | AlignHorizontal=Center；Title=`蓝牙小车` |
| **VerticalArrangement** | `Root` | Width=Fill parent，Height=Fill parent |
| **HorizontalArrangement** | `TopBar` | Width=Fill parent |
| **Button**（在 TopBar 里） | `BtnConnect` | Text=`连接`，Width=`40 percent` |
| **ListPicker**（在 TopBar 里） | `PickDevice` | Text=`选设备`，Width=`40 percent` |
| **HorizontalArrangement** | `StatusBar` | Width=Fill parent |
| **Label** | `LblState` | Text=`状态 待机`，Width=`33 percent` |
| **Label** | `LblVbat` | Text=`电压 --`，Width=`33 percent` |
| **Label** | `LblLoss` | Text=`丢包 --`，Width=`33 percent` |
| **Canvas** | `PadCanvas` | Width=Fill parent，Height=`260`，BackgroundColor=`浅灰` |
| **ImageSprite**（拖进 Canvas） | `Knob` | Picture=一张 40×40 的圆点 png，Width=40，Height=40，Interval=100 |
| **HorizontalArrangement** | `ThrRow` | Width=Fill parent |
| **Label** | `LblThr` | Text=`油门 0`，Width=`30 percent` |
| **Slider** | `SldThr` | MinValue=`-100`，MaxValue=`100`，ThumbPosition=`0`，Width=`70 percent` |
| **HorizontalArrangement** | `BtnRow` | Width=Fill parent |
| **Button** | `BtnStop` | Text=`停车`，BackgroundColor=`红`，Width=`45 percent` |
| **Button** | `BtnRecover` | Text=`脱困`，BackgroundColor=`橙`，Width=`45 percent` |
| **BluetoothClient** | `BT` | （不可见组件，在 Connectivity 分类） |
| **Clock** | `TickTx` | TimerInterval=`40`（25 Hz） |
| **Clock** | `TickRx` | TimerInterval=`100`（10 Hz） |
| **Notifier** | `Note` | — |

> 需要一个 40×40 的圆点图片：用画图工具画个白圆存成 `knob.png`，上传到 Media。

---

## 2. 变量（Blocks → Built-in → Variables）

拖两个 `initialize global` 积木：

| 变量 | 初值 | 用途 |
|---|---|---|
| `seq` | `0` | 指令序号，车端用它算丢包率 |
| `steer` | `0` | 摇杆当前转向值 |

> App Inventor 的全局变量必须在 **"initialize global name to"** 积木里声明，
> 后续要用 **"set global name to"** 和 **"get global name"** 两块不同的积木。

---

## 3. 积木（6 组，照抄）

### 3.1 连接按钮

```
when  BtnConnect . Click
do    if    call BT . IsConnected
      then  call BT . Disconnect
            set BtnConnect . Text  to  "连接"
            set LblState . Text  to  "状态 待机"
      else  call PickDevice . Open
```

> `BT.IsConnected` 在 Blocks → `BT` → 属性区；`BT.Disconnect` 在方法区。

### 3.2 选中设备 → 连接

```
when  PickDevice . AfterPicking
do    set BT . DeviceName  to  PickDevice . Selection
      if    call BT . Connect
      then  set BtnConnect . Text  to  "已连接"
            set LblState . Text  to  "状态 在线"
      else  call Note . ShowAlert  :  "连接失败，检查配对和蓝牙开关"
```

> 配对要先在**手机系统设置**里做（默认 PIN `1234` 或 `0000`），App 里的列表才会出现 HC-05。

### 3.3 发送（25 Hz）

```
when  TickTx . Timer
do    if    call BT . IsConnected
      then  set global seq  to  remainder of  ( get global seq  +  1 )  ÷  256
            set global steer  to  call PadCanvas ... （见 3.4，摇杆已写入）
            call BT . SendText
                 join  "C,"  get SldThr . ThumbPosition  ","  get global steer
                       ",0,"  get global seq  "\n"
```

> ⚠️ **末尾的 `\n` 不能漏**，车端是按行解析的。`join` 在 Text 分类里。
> 数字会自动转文本，不用转。

### 3.4 摇杆（只左右动）

```
when  PadCanvas . Dragged  (x, y)
do    set Knob . X  to  x
      set Knob . Y  to  ( PadCanvas . Height / 2 )      ← 纵向锁死，只做转向
      set global steer  to  round ( ( x - PadCanvas.Width / 2 ) / ( PadCanvas.Width / 2 ) * 100 )
      if    get global steer  >  100  then  set global steer  to  100
      if    get global steer  <  -100 then  set global steer  to  -100
```

> 单轴摇杆 + 滑块油门，比双摇杆更好上手：**过弯时手指只做一件事**。

### 3.5 接收遥测（10 Hz）

```
when  TickRx . Timer
do    if    call BT . IsConnected
      then  if    call BT . BytesAvailableToReceive  >  0
            then  set global tele  to  call BT . ReceiveText  :  -1
                  set global parts  to  split ( get global tele ) at  ","
                  if    select list item ( get global parts , 1 )  =  "T"
                  then  set LblVbat . Text  to  join "电压 " ( select list item ( get global parts , 2 ) / 1000 ) " V"
                        set LblLoss . Text  to  join "丢包 " ( select list item ( get global parts , 3 ) ) " %"
                        if    select list item ( get global parts , 4 )  =  "1"
                        then  set LblState . Text  to  "状态 在线"
                        else  set LblState . Text  to  "状态 保护/断开"
```

> `split ... at` 在 Lists → Lists 分类；`select list item` 也在那里。
> **电压和丢包两个数字不是装饰**：车不动时先看电压是否 <5.5 V，再看丢包是否飙高——2 秒能省半小时乱猜。

### 3.6 停车 / 脱困

```
when  BtnStop . Click
do    set SldThr . ThumbPosition  to  0
      if    call BT . IsConnected
      then  call BT . SendText  join "C,0,0,1," ( get global seq ) "\n"

when  BtnRecover . Click
do    if    call BT . IsConnected
      then  call BT . SendText  join "C,0,0,4," ( get global seq ) "\n"
            call Note . ShowAlert  :  "脱困中：倒车 0.4 s + 原地转 0.6 s"
```

> flags 位：bit0=刹车(1)、bit2=脱困(4)。

---

## 4. 10 分钟自检（按顺序，别跳）

| 步骤 | 预期 | 不对时查 |
|---|---|---|
| 1. 手机系统里配对 HC-05 | 配对成功 | PIN 1234/0000；蓝牙已开 |
| 2. App 点"连接"→选设备 | 显示"已连接" | 是否先配对；HC-05 是否已被别的 App 占着 |
| 3. 推油门滑块到底 | 车轮转 | 固件死区 `PARAM_DEADBAND` 太大 |
| 4. 手指在灰区左右拖 | 差速转向 | 摇杆的 x 计算是否写错分母 |
| 5. 看电压标签 | 显示 5.8 V 左右 | 分压电阻与 `VBAT_DIV_RATIO` 是否一致 |
| 6. 点"停车" | 立即停 | flags 位是否写成 1 |
| 7. 关掉手机蓝牙 | 车 0.5 s 内停 | 固件 `PARAM_FAILSAFE_MS` |
| 8. 点"脱困" | 倒车再原地转 | flags 位是否写成 4 |

---

## 5. 交付要求（关系到课程分，不是可选项）

- 菜单 **Projects → Export .aia** → 存 `software/app/car_rc.aia`
- 菜单 **Build → Android App (.apk)** → 存 `software/app/car_rc.apk`
- `software/app/README.md` 写：怎么装、怎么连、四个按钮干什么、协议格式
- **手机装上 APK 实测一次**再提交（只存文件不验证，等于没做）

> 课程《备课方案》明确要求：前端交付 = 可安装 APK + 连接状态 + 五个基础动作 + 松手停止 + 指令日志。
> 本方案已包含前四项；**"指令日志"目前缺**，若时间允许加一个 `ListPicker`/`Label` 显示最近 5 条指令即可。

---

## 6. 常见错误（照这个排查，别乱试）

| 现象 | 原因 | 解法 |
|---|---|---|
| 设备列表是空的 | 没在系统里配对 | 先配对，再进 App |
| 连上但车不动 | 漏了 `\n`；或蓝牙 TX/RX 没交叉 | 用串口助手发同一行验证 |
| 车动一下就停 | 没在 40 ms 定时器里持续发 | 检查 `TickTx.Interval`=40 |
| 遥测是空白 | 车端没发；或波特率不对 | 固件与 App 都 115200 |
| 电压一直显示 0 | ADC 引脚接错 / 分压没接 | 万用表对比实测 |
| 数字变成小数一长串 | 没做除法取整 | 用 `round` 包一层 |
| 一进 App 就崩 | `Knob` 没放进 Canvas | ImageSprite 必须在 Canvas 里 |

---

## 7. 如果时间不够（兜底顺序）

1. **能用**：现成"蓝牙串口助手"发 `F/B/L/R/S`（固件已支持，今天就能跑）
2. **像样**：本搭建单做到第 3.3 节（能发指令）就够比赛用
3. **完整**：再加遥测显示与脱困键

> 优先级：**车能跑 > App 好看**。README 里如实写"使用自建 App Inventor 遥控端 + ASCII 协议"，不会掉分。
