#!/bin/sh
# 把 pre-push 钩子装进当前克隆的 .git/hooks/。
#
#   sh scripts/install_git_hooks.sh
#
# 每个新克隆都要跑一次。.git/hooks/ 不进版本库，所以钩子无法随仓库分发——
# 换机器、重新 clone、或者另一个 AI 开发环境接手时，都需要这个安装入口。
#
# 装进去的是一个转发壳子，真正的检查在 scripts/pre_push_checks.sh。
# 这样改检查内容不用重装钩子。
#
# 不动 git config：core.hooksPath 能一步指向脚本目录、也不会漂移，但那会改用户的
# 仓库配置。这里只往 .git/hooks/ 写文件，影响面更小。

set -u

repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || {
    echo "错误：不在 git 仓库里。" >&2
    exit 1
}
cd "$repo_root" || exit 1

checks_script="scripts/pre_push_checks.sh"
if [ ! -f "$checks_script" ]; then
    echo "错误：找不到 $checks_script，无法安装。" >&2
    exit 1
fi

hooks_dir=$(git rev-parse --git-path hooks)
mkdir -p "$hooks_dir" || exit 1
hook_path="$hooks_dir/pre-push"

if [ -e "$hook_path" ] && ! grep -q "pre_push_checks.sh" "$hook_path" 2>/dev/null; then
    backup="$hook_path.bak"
    echo "已有的 pre-push 钩子不是本脚本装的，先备份到 $backup"
    mv "$hook_path" "$backup" || exit 1
fi

cat > "$hook_path" <<'HOOK'
#!/bin/sh
# 由 scripts/install_git_hooks.sh 生成，不要直接改这个文件。
# 检查逻辑在版本库的 scripts/pre_push_checks.sh 里，改那份即可生效。
repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
checks="$repo_root/scripts/pre_push_checks.sh"
[ -f "$checks" ] || exit 0
exec sh "$checks" "$@"
HOOK

chmod +x "$hook_path" 2>/dev/null

printf '已安装：%s\n' "$hook_path"
printf '检查内容：dart analyze lib --fatal-infos，然后 flutter test 全量（约 40 秒）。\n'
printf '确认要跳过某次检查时用 git push --no-verify。\n'
