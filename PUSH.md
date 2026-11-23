# 推送到 GitHub（3 条命令）

> 仓库已在本地提交好（5 个提交、25 个文件），只差"加远程 + 推"。
> **为什么我不能替你推**：这台机器上 Git 没有任何身份配置，也没有保存 GitHub 凭据
> （`git config user.name / user.email / credential.helper` 全为空），推送会被 GitHub 拒绝。

---

## 方式 A：你自己在终端里推（推荐，安全）

在 `桌面\蓝牙小车\repo` 目录下打开 PowerShell，依次执行：

```powershell
# 1) 换成你的名字和邮箱（会写进提交记录）
git config user.name  "你的名字"
git config user.email "你的邮箱"

# 2) 关联你建好的空仓库（把 URL 换成你自己的）
git remote add origin https://github.com/<你的用户名>/<仓库名>.git

# 3) 推送（首次会弹出浏览器让你登录 GitHub）
git push -u origin main
```

**弹窗登录**是 Git Credential Manager 的标准流程，登录后凭据会存进 Windows 凭据管理器，
以后推送不用再输入。

### 如果提交作者想改成你的名字

上面第 1 步设置的只是**之后**的提交。要让已有的 5 个提交也显示你的名字：

```powershell
git rebase --root --exec "git commit --amend --no-edit --reset-author"
```

（会重写 5 个提交的作者信息，因为还没推送，所以安全。）

---

## 方式 B：给我一个令牌，我直接推

如果你希望我直接完成，需要两样东西：

1. **仓库地址**：`https://github.com/<用户名>/<仓库名>.git`
2. **一个 fine-grained token**（GitHub → Settings → Developer settings → Personal access tokens → Fine-grained tokens）：
   - Repository access：**只选这一个仓库**
   - Permissions：**Contents = Read and write**
   - Expiration：**7 天**（够用即可）

给我之后我执行：

```powershell
git remote add origin https://<token>@github.com/<用户名>/<仓库名>.git
git push -u origin main
```

> ⚠️ **安全提醒**：令牌会出现在对话记录里。推完请立刻在 GitHub 上 **Revoke** 掉。
> 权限只给 Contents: write、只限这一个仓库、有效期 7 天，可以把风险压到最低。

---

## 推完之后检查这几项

| 检查 | 怎么看 |
|---|---|
| 仓库是 **Public** | 设置页 → Danger Zone → Change visibility |
| 三个目录都在 | 首页应能看到 `software/` `hardware/` `structure/` |
| README 能正常渲染 | 首页直接显示介绍与分工表 |
| APK 能下载 | 进入 `software/app/` 点 `car_rc.apk` → Download |
| 提交历史在 | 点 "commits"，应看到 5 条分模块提交 |

---

## 仓库里现在有什么（25 个文件）

```
repo/
├── README.md            项目介绍、模块分工、设计决策、复现步骤
├── LICENSE              MIT
├── .gitignore
├── software/
│   ├── README.md        固件说明（引脚表、协议、调参流程）
│   ├── firmware/        config.h / firmware.ino / link.* / motors.*
│   └── app/             README、car_rc.apk、car_rc.aia、android/ 源码
├── hardware/
│   ├── README.md        电源链、网表、布线要点
│   ├── 原理图_v1.png
│   ├── 蓝牙小车主板.kicad_sch
│   ├── 原理框图_v1.png
│   └── App布局_v1.1.png
└── structure/
    └── README.md        结构约束、当前方案、打印进展
```

**没有放进去的**：课程 docx、微信截图、作战文档（00–14）、各种 zip —— 这些是私人材料，
不适合出现在比赛仓库里。
