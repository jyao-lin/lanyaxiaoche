# 15 · 接入嘉立创 EDA 的 API Gateway

> 目标：让 AI 直接操作你正在运行的嘉立创 EDA 专业版（读工程、放元件、画线、跑 DRC、导出 Gerber）。
> 当前进度：**bridge 服务已就绪，等 EDA 端安装扩展**。

---

## 一、已经完成的部分（我这边）

| 项 | 状态 |
|---|---|
| 官方技能 `easyeda-api` | 已安装（含 120+ API 参考、格式文档、bridge 脚本） |
| Node 运行时 | 已就绪 `C:\Users\26332\Tools\node22\node.exe`（v22.14.0） |
| bridge 依赖 `ws` | 已安装到技能目录 |
| **bridge 服务** | **运行中**，PID `17724`，监听 `127.0.0.1:49620` |

**服务自检**（刚才实测）：

```json
{"service":"easyeda-bridge","status":"ok","edaConnected":false,"edaWindowCount":0}
```

`edaConnected: false` —— 说明服务端活着，但 EDA 还没连上来。

### bridge 提供的能力

| 端点 | 用途 |
|---|---|
| `GET /health` | 健康检查 + EDA 连接状态 |
| `GET /eda-windows` | 列出已连接的 EDA 窗口 |
| `POST /execute` | **在 EDA 里执行 JS 代码**（核心能力） |
| `ws://localhost:49620/eda` | EDA 扩展连这个 |
| `ws://localhost:49620/agent` | AI 连这个 |

---

## 二、需要你做的（3 步，约 2 分钟）

### 第 1 步：打开扩展管理器

嘉立创 EDA 专业版顶部菜单：

- 新版：**高级 → 扩展管理器**
- 旧版：**设置 → 扩展 → 扩展管理器…**

### 第 2 步：安装 `run-api-gateway`

两种方式任选：

- **在线安装**：在扩展管理器里搜 `run-api-gateway`，点安装
- **本地导入**：从 <https://jlc-ext.com/item/oshwhub/run-api-gateway> 下载 `.eext`，然后点「导入」选该文件

### 第 3 步：启用 + 开权限（最容易漏）

装完后切到「**已安装**」列表，点这个扩展：

- [ ] 勾选**启用**
- [ ] 勾选「**外部交互**」权限 ← **不开这个，WebSocket 连不上 bridge**

> 有些版本还要勾「显示在顶部菜单」。勾不勾都行，扩展加载后会自动连 bridge。

---

## 三、装好后告诉我，我来验证

我会执行：

```powershell
Invoke-WebRequest http://127.0.0.1:49620/health
Invoke-WebRequest http://127.0.0.1:49620/eda-windows
```

看到 `edaConnected: true` 且 `edaWindowCount ≥ 1` 就说明通了。

---

## 四、通了以后能做什么

用 `POST /execute` 在 EDA 里跑 JS，可直接调用专业版 API。对你的板子最有用的是这几类：

| 能力 | 对应 API | 用在哪 |
|---|---|---|
| 读当前工程/文档 | `eda.dmt_Project`、`eda.dmt_EditorControl` | 确认打开的工程是哪个 |
| 放置元件 | `SCH_PrimitiveComponent` | 批量放模块焊盘、电阻电容 |
| 画线/网络标签 | `SCH_PrimitiveWire`、`SCH_PrimitiveAttribute` | 按网表自动连线 |
| 改动 PCB 图元 | `PCB_Primitive*` | 批量移动、改线宽 |
| 跑 DRC | `PCB_Drc` | 布线后自检 |
| 导出制造数据 | `PCB_ManufactureData` | 出 Gerber / BOM / 坐标 |

**最实际的用法**：把 `08_原理图施工单.md` 的网表喂给它，让它在工程里批量放件、打网标、连线，
你只做检查和布局——比手点快一个数量级。

---

## 五、注意事项

1. **bridge 必须在后台常驻**。我起的是独立进程，关掉命令行窗口不影响它；重启电脑后需要重新启动（脚本见下）。
2. **端口固定在 49620**（技能会在 49620–49629 里自动挑）。如果 49620 被占，它会顺延，届时以 `/health` 返回为准。
3. **扩展的「外部交互」权限是硬门槛**。没有它，扩展能装能启用，但连不上 bridge，现象就是 `edaConnected` 永远是 false。
4. **只监听 127.0.0.1**，不会暴露到局域网。

---

## 六、一键启停（我写的脚本）

```powershell
Invoke-Expression (Get-Content C:\Users\26332\Desktop\蓝牙小车\tools\eda_bridge.ps1 -Raw -Encoding UTF8)

Get-EdaStatus      # 看 bridge 与 EDA 连接状态
Start-EdaBridge    # 启动（已在跑则跳过）
Stop-EdaBridge     # 停止
```

---

## 七、如果装不上扩展

兜底方案：仍然用「我出网表 + 你手画」的方式。
我已经给了 `08_原理图施工单.md`（逐脚网表）、`10_板子焊接布局方案.md`（布局）、《原理图_v1.png`（图）。
**11/27 打样死线不变**，别为了接 API 卡住 PCB。
