#!/bin/bash
# 以你的账号运行（不用 sudo）：ops/install-collectors.sh
# 装定时任务：邮箱采集、飞书采集（每 10 分钟），知识库备份到 GitHub（每天 03:00）。
# 各自满足前提才装（填好 mail.env / 运行过 feishu_auth.py / 免密规则里有 backup-kb.sh）。可重复运行。
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
STATE="$HOME/.agentos"
ENV_FILE="$STATE/mail.env"

mkdir -p "$STATE/logs"
chmod 700 "$STATE"

# 装一个 launchd 定时任务：install_job <名字>，模板是 ops/launchd/com.agentos.<名字>.plist
install_job() {
  local name="$1"
  local plist="$HOME/Library/LaunchAgents/com.agentos.$name.plist"
  local label="gui/$(id -u)/com.agentos.$name"
  mkdir -p "$(dirname "$plist")"
  sed -e "s#__HOME__#$HOME#g" -e "s#__REPO__#$REPO#g" "$REPO/ops/launchd/com.agentos.$name.plist" > "$plist"
  plutil -lint "$plist" >/dev/null
  launchctl bootout "$label" 2>/dev/null || true
  # bootout 是异步的，旧服务没退干净就 bootstrap 会报 Input/output error
  for _ in {1..20}; do launchctl print "$label" &>/dev/null || break; sleep 0.5; done
  launchctl bootstrap "gui/$(id -u)" "$plist"
}

# ---------- 邮箱 ----------
if [[ ! -f "$ENV_FILE" ]]; then
  cat > "$ENV_FILE" <<'EOF'
# 邮箱 IMAP 只读采集。授权码在邮箱网页版「设置」里开启 IMAP 后生成，不是登录密码
# QQ 邮箱 imap.qq.com ｜ 163 邮箱 imap.163.com ｜ 腾讯企业邮 imap.exmail.qq.com
# Gmail imap.gmail.com（国内要代理开 TUN/全局模式，IMAP 不走 HTTP 代理）
MAIL_IMAP_HOST=
MAIL_USER=
MAIL_PASSWORD=
# 多个文件夹用逗号隔开；第一次拉最近几天
MAIL_FOLDERS=INBOX
MAIL_INITIAL_DAYS=7
EOF
  echo "已生成 ${ENV_FILE}，要采邮件就按教程第十步填好 MAIL_IMAP_HOST / MAIL_USER / MAIL_PASSWORD，再运行 ~/AgentOS/ops/install-mac.sh"
fi
chmod 600 "$ENV_FILE"

if grep -qE '^MAIL_PASSWORD=.+' "$ENV_FILE"; then
  echo "==> 邮箱：测试登录"
  if /usr/bin/python3 "$REPO/ops/collect_mail.py" --check; then
    install_job collect-mail
    echo "==> 邮箱：先拉一次"
    /usr/bin/python3 "$REPO/ops/collect_mail.py" || echo "    （这次拉取有报错，见上面；定时任务已装好，下次会重试）"
    echo "    之后每 10 分钟自动拉。日志：$STATE/logs/collect-mail.log"
  else
    echo "    ⚠️ 邮箱登录失败（看上面的原因，检查 mail.env），邮件采集这次没装；其他照装"
  fi
else
  echo "==> 邮箱还没填，跳过"
fi

# ---------- 飞书 ----------
if [[ -f "$STATE/feishu_user_token.json" ]]; then
  install_job collect-feishu
  echo "==> 飞书：先拉一次"
  /usr/bin/python3 "$REPO/ops/collect_feishu.py" || echo "    （这次拉取有报错，见上面；定时任务已装好，下次会重试）"
  echo "    之后每 10 分钟自动拉。日志：$STATE/logs/collect-feishu.log"
else
  echo "==> 飞书还没以你本人身份授权，跳过（先运行：python3 $REPO/ops/feishu_auth.py）"
fi

# ---------- 讯飞录音笔（可选）----------
# 装了客户端、并且授权过（凭据由讯飞客户端存在 ~/.iflyrec-assistant/prod/）才装；没授权就装的话每 10 分钟报一次「授权失效」
if [[ -f "$STATE/iflyrec-skill/scripts/recording_assistant.py" && -f "$HOME/.iflyrec-assistant/prod/credentials.json" ]]; then
  install_job collect-iflyrec
  echo "==> 讯飞录音笔：先拉一次"
  /usr/bin/python3 "$REPO/ops/collect_iflyrec.py" || echo "    （这次拉取有报错，见上面；授权失效就重跑 ~/AgentOS/ops/install-iflyrec.sh）"
  echo "    之后每 10 分钟自动拉。日志：$STATE/logs/collect-iflyrec.log"
else
  launchctl bootout "gui/$(id -u)/com.agentos.collect-iflyrec" 2>/dev/null || true
  echo "==> 讯飞录音笔没接（或还没授权），跳过（要接就做教程第十五步）"
fi

# ---------- 提取文字（图片识字、PDF / Word / PPT 正文）----------
# 只用 macOS 自带的 Vision、PDFKit、textutil 和系统 Python，不用装东西。第一次原文多，要跑几轮才做完。
install_job extract-text
echo "==> 提取文字：每 10 分钟一轮（每轮最多 4 分钟），结果存成原文件旁边的 .txt。日志：$STATE/logs/extract-text.log"

# ---------- 每日复盘 ----------
if grep -qE '^OWNER_OPEN_ID=.+' "$STATE/bridge.env" 2>/dev/null; then
  install_job daily-review
  echo "==> 每日复盘：每天 23:00 写复盘并推到飞书和微信。日志：$STATE/logs/daily-review.log（手动试跑：$REPO/ops/daily-review.sh）"
else
  echo "==> 每日复盘跳过：bridge.env 里还没有 OWNER_OPEN_ID（先做教程第八步「绑定你自己」）"
fi

# ---------- 知识库备份 ----------
if ! "$REPO/ops/push-kb.sh" --check; then
  launchctl bootout "gui/$(id -u)/com.agentos.push-kb" 2>/dev/null || true
  echo "==> 知识库备份跳过（原因见上一行）"
elif sudo -n -l 2>/dev/null | grep -q "ops/backup-kb.sh"; then
  install_job push-kb
  echo "==> 知识库：每天 03:00 备份到 GitHub。日志：$STATE/logs/push-kb.log（手动备份：$REPO/ops/push-kb.sh）"
else
  echo "==> 知识库备份跳过：免密规则里还没有 backup-kb.sh，先重跑一次 sudo $REPO/ops/bootstrap-mac.sh"
fi
