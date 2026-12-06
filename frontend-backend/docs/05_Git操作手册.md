# 05 · Git 操作手册（第一周 + 第二周 + 第三周作业）

> 对应课程三次 Git 要求：
> - 第一周：克隆仓库、建个人分支、改个人介绍、提交并合并，**验收时能展示分支和提交记录**
> - 第二周：每人至少一次功能分支 + 一次合并，提交信息说明"做了什么"
> - 第三周：把稳定版本打统一标签，保留可现场演示的提交

---

## 0. 一次性配置（新电脑才需要）

```bash
git config --global user.name  "你的名字"
git config --global user.email "你的邮箱"
git config --global init.defaultBranch main
```

---

## 1. 第一周：分支 → 提交 → 合并

```bash
# 1) 拿到仓库（老师给的是模板仓库时用 clone；自建仓库用 init）
git clone <仓库地址>
cd chat-room

# 2) 建个人分支（命名规范：feat/功能 或 docs/内容）
git checkout -b docs/self-intro

# 3) 改内容：新建 docs/成员介绍.md 写三行
#    姓名 / 负责模块 / 这周想解决的问题

# 4) 提交（信息写"做了什么"，不写"update"）
git add docs/成员介绍.md
git commit -m "docs: 添加个人介绍（姓名+负责模块+本周目标）"

# 5) 推上去
git push -u origin docs/self-intro

# 6) 合并回主分支（本地合并）
git checkout main
git pull
git merge --no-ff docs/self-intro -m "merge: 合入个人介绍分支"
git push

# 7) 验收时给老师看这两条命令的输出
git log --oneline --graph --all
git branch -a
```

**验收要点：** 老师要看的是"有分支、有合并、提交信息能读懂"。
一条 `git commit -m "update"` 的记录等于没做。

---

## 2. 第二周：功能分支 + 合并 + 测试

```bash
git checkout -b feat/message-recall
# 改 app/service.py 的 can_recall + 加 tests/test_service.py 的用例

git add app/service.py tests/test_service.py
git commit -m "feat(recall): 实现撤回规则（本人+120秒内），补 5 条边界测试"
git push -u origin feat/message-recall
```

**提交信息写法（推荐 Conventional Commits 的简化版）：**

```
<类型>(<模块>): <做了什么>

feat(recall): 实现撤回规则（本人+120秒内）
fix(ws): 昵称含中文时连接被截断
test(nickname): 补空昵称与超长昵称边界
docs(readme): 补启动命令与局域网访问
```

**一次提交只做一件事。** `feat + 顺手改了个 bug + 更新了 README` 混在一条里，
出问题时无法回滚到干净状态。

---

## 3. 第三周：打标签，留一个能演示的提交

```bash
# 确认测试全绿再打标签
pytest -v

git tag -a v1.0-demo -m "可现场演示版：收发+历史+撤回+22个测试通过"
git push origin v1.0-demo

# 验收时证明"这个标签对应的代码能跑"
git checkout v1.0-demo
pytest -v
```

> **为什么必须打标签：** 演示当天如果主分支上有半成品改动，标签能一键回到稳定状态。
> 这是"能交差"和"现场翻车"的分界线。

---

## 4. 常用救命命令

| 情况 | 命令 |
|---|---|
| 改乱了想丢掉未提交的改动 | `git checkout -- .` |
| 想撤销最近一次提交但保留改动 | `git reset --soft HEAD~1` |
| 提交信息写错（还没 push） | `git commit --amend -m "新的信息"` |
| 看某次提交改了什么 | `git show <commit-id>` |
| 看当前工作区与上次提交的差异 | `git diff` |
| 合并冲突了 | 打开冲突文件，删掉 `<<<<<<<` `=======` `>>>>>>>` 标记，保留正确内容，然后 `git add` + `git commit` |
| 误提交了 `chat.db` | 加 `.gitignore` 后 `git rm --cached chat.db` |

---

## 5. 必须提交与必须忽略

**要提交：** `app/` `static/` `tests/` `docs/` `README.md` `requirements.txt` `run.bat` `.gitignore`

**要忽略（写进 `.gitignore`）：**

```gitignore
.venv/
__pycache__/
*.pyc
chat.db
chat.db-wal
chat.db-shm
.pytest_cache/
```

> 数据库文件不要提交：里面有测试数据，而且会让仓库越来越臃肿。
> 别人克隆后第一次启动会自动建库（`repository.init_db()` 在启动时执行）。

---

## 6. 验收时老师可能问的三句

| 问题 | 回答要点 |
|---|---|
| "这个分支合并过吗？" | 打开 `git log --graph --all`，指出 merge 节点 |
| "这条提交做了什么？" | 随便点一条，讲清改了哪个文件、为什么 |
| "怎么回滚到上一个能跑的版本？" | `git checkout v1.0-demo` 或 `git revert <id>` |
