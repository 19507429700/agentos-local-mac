# AgentOS（Mac 版）

## 个人电脑独立版

基于 [历史提交 2d6e824](https://github.com/19507429700/agentos-mac/commit/2d6e824a7ce0a9dc3b347851ed4c47d4d7ba9009)。此历史版本支持 Claude 订阅和 Claude Code 配兼容 API，未接入 CodeBuddy，不含微信数据库采集。无需团队网站账号，不连接团队资料库。手机飞书机器人由这台电脑运行，电脑关机或休眠期间无法处理请求。飞书、邮件和模型服务需要联网，使用者自行配置账号、权限和密钥。处理内容可能发送给所选服务商。

请先读 [本机安装教程](docs/deploy-mac.md)。仅适合新安装。已有 AgentOS 的电脑请勿覆盖目录或重复绑定同一个机器人。安装脚本会设置本机后台任务。跳过可选的个人 Git 备份配置即可不启用知识库推送。不要把私人数据提交到模板仓库。

下载源码（需有本仓库读取权限，在个人主目录执行）

    git clone -o upstream https://github.com/19507429700/agentos-local-mac.git AgentOS

已按上面下载后，跳过教程中重复的克隆与重命名操作。以后更新请在 AgentOS 文件夹执行 git pull --ff-only upstream main，再按安装教程更新本机运行环境。若已配置个人备份并出现分支分叉，请先保留本机修改，勿强制覆盖。


个人 AI 助理：在手机飞书里一句话派活；它自动读你的飞书聊天、文档、邮件、讯飞录音，每晚写复盘推到手机；出合同、出文件、写飞书文档、起草邮件，对外发送前要你点头。方案见 [docs/plan.md](docs/plan.md)。

**怎么装：照着 [docs/deploy-mac.md](docs/deploy-mac.md) 一步步做。** 核心就是一条可以重复运行的安装脚本：

```bash
~/AgentOS/ops/install-mac.sh
```

## 它在 Mac 上怎么跑

- 手机上装飞书当遥控器；Mac 一直开着、插着电。
- AI 跑在一个隐藏的系统账号 `agentos` 里，**从系统层面就读不到你的钥匙**；它干活的地方是运行副本 `/Users/agentos/agentos`。
- 代码在你自己账号的 `~/AgentOS`；钥匙在 `~/.agentos`（只有你能读）；采集的原文 `spaces/me/raw/` 不上传 GitHub。
- 飞书机器人和定时任务由 launchd 管，名字以 `com.agentos.` 开头；日志在 `~/.agentos/logs/`。

## 底座

默认用 Claude 订阅（Claude Code + 一年期令牌，国内要开代理）；也可以换成 DeepSeek 等其他公司的接口，见部署文档「底座怎么选」。

## 目录

```
CLAUDE.md             AI 的总规则
.claude/              AI 的权限 settings.json、技能 skills/
spaces/me/kb/         知识库：profile.md、people/、projects/、daily/、decisions.md
spaces/me/raw/        采集原文，不进 Git
ops/                  安装脚本、飞书机器人（bridge/）、采集、复盘、备份、检索、出文件
ops/launchd/          定时任务的配置模板
docs/                 部署文档、方案
```

## 日常

- 拉更新：`git -C ~/AgentOS pull --no-edit upstream main`，再 `~/AgentOS/ops/install-mac.sh`
- 只改了代码、重启飞书机器人：`~/AgentOS/ops/deploy.sh`
- 检查底座：`~/AgentOS/ops/check-agent.sh`
- 手动补写某天的复盘：`~/AgentOS/ops/daily-review.sh 2026-11-09`
- 手动备份知识库：`~/AgentOS/ops/push-kb.sh`
- 离线测试：`/usr/bin/python3 -m unittest discover -s ~/AgentOS/ops -p 'test_*.py'`
