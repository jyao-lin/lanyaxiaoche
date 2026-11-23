# app/ —— 手机遥控 App（MIT App Inventor）

单人参赛：App 由本人独立搭建（界面、连接逻辑、遥测显示）。

> ## ⚡ 先试 `car_rc.aia`（已生成，可直接导入）
>
> 目录里的 **`car_rc.aia`** 是一个可直接导入的最小可用版：
> **连接/断开 + 选设备 + 前进/后退/左转/右转/停止**（发单字符 `F/B/L/R/S`，固件已支持，不需要换行）。
>
> **导入步骤：** 打开 <http://ai2.appinventor.mit.edu> → 登录 → `Projects` → `Import project (.aia) from my computer` → 选 `car_rc.aia`
> → 进入后点 `Build` → `Android App (.apk)` → 扫码安装。
>
> 若导入报错，把**报错原文**发给我；也可以用本文件下面的手工搭建流程（40 分钟必成）。
> 想加遥测（电压/丢包）与一键脱困，按 `12_App搭建单.md` 的积木继续加。


---

## 0. 先用 0 开发量的方案跑通车

**顺序不能反：** 先用现成 App 验证车能跑，再做自己的 App。

1. 手机装任意「蓝牙串口助手 / Bluetooth Terminal」
2. 配对 `HC-05`（默认密码 `1234` 或 `0000`）
3. 发送文本（**必须带换行**）：
   ```
   C,60,0,0,1
   ```
   车轮应当向前转；`C,-60,0,0,2` 后退；`C,0,50,0,3` 原地左转。

**能收到 `T,7850,0,1,45` 这样的回传，说明双向链路通了。** 之后再去做 App。

---

## 1. 组件清单（Designer）

| 组件 | 类型 | 命名 | 关键属性 |
|---|---|---|---|
| BluetoothClient | 连接 | `BT` | — |
| 时钟 | Clock | `TickTx` | TimerInterval = **40**（25 Hz） |
| 时钟 | Clock | `TickRx` | TimerInterval = **100**（10 Hz） |
| 按钮 | Button | `BtnConnect` | Text = "连接" |
| 列表选择框 | ListPicker | `PickDevice` | Text = "选择设备" |
| 水平/垂直布局 | Layout | `Pad` | 放摇杆区 |
| 画布 | Canvas | `PadCanvas` | Width/Height = **240**（像素） |
| 球形精灵 | ImageSprite | `Knob` | 需要一张小圆点图（10×10 png） |
| 滑块 | Slider | `SldThr` | MinValue=−100, MaxValue=100, ThumbPosition=0 |
| 标签 | Label | `LblVbat` | Text = "电压 --" |
| 标签 | Label | `LblLoss` | Text = "丢包 --" |
| 标签 | Label | `LblState` | Text = "状态 待机" |
| 按钮 | Button | `BtnRecover` | Text = "脱困" |
| 按钮 | Button | `BtnStop` | Text = "停车" |

> **为什么摇杆之外还留一个滑块？** 摇杆控制转向，滑块控制油门——
> 单手可以"定速巡航 + 只手打方向"，过弯时比双摇杆稳得多。这是单人调车很实用的一招。

---

## 2. 积木逻辑（照抄）

### 2.1 连接

```
当 BtnConnect.点击
    如果 调用 BT.IsConnected
        调用 BT.Disconnect
        设置 BtnConnect.Text 为 "连接"
    否则
        调用 PickDevice.Open   // 打开配对列表
```

```
当 PickDevice.选择完成 (result)
    设置 BT.DeviceName 为 result
    如果 调用 BT.Connect
        设置 BtnConnect.Text 为 "已连接"
        设置 LblState.Text 为 "状态 在线"
    否则
        调用 提示框 显示 "连接失败"
```

### 2.2 发送（25 Hz）

需要一个全局变量 `seq`（初始 0）。

```
当 TickTx.计时器
    如果 调用 BT.IsConnected
        设置 seq 为 (seq + 1) mod 256 的余数
        设置 throttle 为 调用 SldThr.ThumbPosition
        设置 steer   为 摇杆转向值            // 见 2.3
        调用 BT.SendText
            连接 "C," , throttle , "," , steer , ",0," , seq , "\n"
```

> 注意两件事：
> 1. **末尾必须有 `\n`**，否则车端收不到完整行
> 2. 字符串拼接用"连接"积木，数字会自动转文本；**不要用带空格的格式**

### 2.3 摇杆取转向值

```
当 PadCanvas.被拖动 (x, y)
    设置 Knob.X 为 x
    设置 Knob.Y 为 120                  // 只横向动，纵向锁死 = 纯转向
    设置 steer 为 四舍五入( (x - 120) / 120 * 100 )
    如果 steer > 100 则 设置 steer 为 100
    如果 steer < -100 则 设置 steer 为 -100
```

> 也可以做成真正的二维摇杆，但**单轴转向 + 滑块油门对新手更不容易误操作**，
> 而且过弯时手指不用同时做两个方向的动作。

### 2.4 接收遥测（10 Hz）

```
当 TickRx.计时器
    如果 调用 BT.IsConnected
        如果 调用 BT.BytesAvailableToReceive > 0
            设置 文本 为 调用 BT.ReceiveText(-1)
            设置 数据 为 调用 列表 从CSV行(文本)      // 拆分 "T,7850,0,1,45"
            如果 取列表项(数据,1) = "T"
                设置 LblVbat.Text 为 连接 "电压 " , 取列表项(数据,2)/1000 , " V"
                设置 LblLoss.Text 为 连接 "丢包 " , 取列表项(数据,3) , " %"
                设置 状态位 为 取列表项(数据,4)
                如果 状态位 = 1
                    设置 LblState.Text 为 "状态 在线"
                否则
                    设置 LblState.Text 为 "状态 断开/保护"
```

> **电压和丢包两个数字不是装饰。** 车突然不动时，先看电压是否 <6.6 V，
> 再看丢包率是否飙高——这两秒能省下你半小时乱猜。

### 2.5 脱困 / 停车

```
当 BtnRecover.点击
    如果 调用 BT.IsConnected
        调用 BT.SendText( "C,0,0,4," & seq & "\n" )     // flags bit2 = 4

当 BtnStop.点击
    设置 SldThr.ThumbPosition 为 0
    如果 调用 BT.IsConnected
        调用 BT.SendText( "C,0,0,1," & seq & "\n" )     // flags bit0 = 1 (刹车)
```

> 脱困键建议做成**大按钮、放右下角**，因为撞墙那一秒你眼睛在看车，不看手机。

---

## 3. 导出与归档（交付物要求）

1. App Inventor 菜单 → **Projects → Export .aia file** → 存为 `car_rc.aia`
2. 菜单 → **Build → Android App (.apk)** → 存为 `car_rc.apk`
3. 两个文件都放进 `software/app/`
4. **手机装上 APK 实测一次**再提交（别只存文件不验证）

---

## 4. 常见问题

| 现象 | 原因 | 解决 |
|---|---|---|
| 列表里找不到 HC-05 | 没配对 / 蓝牙没开 | 先在**系统设置**里配对，再进 App |
| 连上但车不动 | 忘了 `\n`；或蓝牙 TX/RX 没交叉 | 用串口助手发同一行验证 |
| 车动了但很卡 | TickTx 间隔太大（>50 ms）| 调到 30–40 ms |
| 推滑块车不动，推到底才动 | 固件 `PARAM_DEADBAND` 太大 | 见 `software/README.md` 第 6 节 |
| 松手车还在跑 | 断连保护没生效 | 检查 `PARAM_FAILSAFE_MS`，确认 `link_poll()` 在主循环里被调用 |
| 遥测显示乱码 | 波特率不对 | 固件与 App 都必须是 115200 |

---

## 5. 兜底方案（时间不够时用这个）

如果 12/1 前 App 还没做出来，**不要卡在这里**：

- 用现成「蓝牙遥控车」类 App：把车的接收逻辑改成它能识别的格式（多为单字节：1=前 2=后 3=左 4=右 0=停），
  在 `link.cpp` 的 `parseLine()` 里加一个分支即可，20 行代码
- 这类 App 没有遥测和脱困键，**响应也偏慢**，属于"能完赛但不快"

**优先级判断：** 一辆能跑完圈的车 > 一个漂亮的 App。README 里如实写"使用通用蓝牙遥控 App + 自定义协议"，不会掉分。
