#!/bin/sh
# 推送前的基线检查：dart analyze lib + flutter test 全量。
#
# 这个文件是版本库跟踪的，改动即时生效，不需要重新跑安装脚本——
# .git/hooks/pre-push 里装的只是一个转发到本文件的壳子。
# 安装方式见 scripts/install_git_hooks.sh。
#
# 为什么用 sh 而不是 .ps1：git 在 Windows 上用自带的 sh 执行 .git/hooks/ 下的
# 钩子，写 sh 就不必再套一层 PowerShell 调用，也避开 .gitattributes 里记的
# 「PowerShell 5.1 按 ANSI 读无 BOM 文件，中文会变乱码」那个坑。
#
# 为什么跑全量测试而不挑子集：1.0.38+134 实测全量 890 项约 40 秒。这个耗时
# 不足以让人养成 --no-verify 的习惯，挑子集反而会漏。
#
# 为什么 analyze 带 --fatal-infos：docs/WORK_LOG.md 的基线是「完全干净，
# 0 issue」，而 dart analyze 默认不把 info 当失败。不加这个开关，钩子就守不住
# 那条基线。

#
# 为什么把输出缓冲起来只在失败时打印：被测代码自己会往 stdout 写东西——
# LogHelper 的 INFO/WARNING、drift 的多实例告警、测试环境下 flutter_tts 的
# MissingPluginException 栈。成功一次就有两百多行，--reporter failures-only
# 管不住它们（那些不是测试报告）。钩子刷屏就等于没人看。

set -u

log_file=""
cleanup() {
    [ -n "$log_file" ] && rm -f "$log_file"
}
trap cleanup EXIT

repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || {
    echo "pre-push: 不在 git 仓库里，跳过检查。" >&2
    exit 0
}
cd "$repo_root" || exit 1

# pre-push 从标准输入收到每条待推送引用：
#   <local ref> <local oid> <remote ref> <remote oid>
# 删除远程分支时 local oid 全为 0。纯删除操作不该触发 40 秒测试。
saw_ref=0
has_update=0
while read -r _local_ref local_oid _remote_ref _remote_oid; do
    saw_ref=1
    case "$local_oid" in
        *[!0]*) has_update=1 ;;
    esac
done

if [ "$saw_ref" -eq 1 ] && [ "$has_update" -eq 0 ]; then
    echo "pre-push: 本次只删除远程引用，跳过基线检查。"
    exit 0
fi

if ! command -v flutter >/dev/null 2>&1; then
    echo "pre-push: PATH 里找不到 flutter，无法验证基线。" >&2
    echo "          装好 Flutter SDK 后重试；确认要跳过时用 git push --no-verify。" >&2
    exit 1
fi

log_file=$(mktemp 2>/dev/null) || log_file="${TMPDIR:-/tmp}/legado-pre-push.$$"
started=$(date +%s)

printf 'pre-push 基线检查（约 40 秒，只在失败时输出详情）\n'

printf '  [1/2] dart analyze lib --fatal-infos ... '
if dart analyze --fatal-infos lib > "$log_file" 2>&1; then
    printf '通过\n'
else
    printf '失败\n\n'
    cat "$log_file"
    printf '\n推送已中止：静态分析没过。\n'
    printf 'docs/WORK_LOG.md 的基线是 0 issue，出现新条目说明是本次改动引入的。\n'
    exit 1
fi

printf '  [2/2] flutter test ... '
if flutter test --reporter failures-only > "$log_file" 2>&1; then
    printf '通过\n'
else
    printf '失败\n\n'
    cat "$log_file"
    printf '\n推送已中止：测试没过。\n'
    printf '基线是 890 通过 / 4 按环境跳过，先修好再推。\n'
    exit 1
fi

printf 'pre-push: 基线通过（%s 秒）。\n' "$(( $(date +%s) - started ))"
exit 0
