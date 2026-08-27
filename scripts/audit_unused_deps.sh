#!/bin/sh
# 审计 pubspec.yaml 里声明的直接依赖，找出全仓零 import 的包。
#
# 用途：这类包升级毫无意义（改的是没人跑的代码），但会拖慢 pub 解析、
# 干扰 `pub outdated` 的判断，还会让人误以为项目在用某个能力。
#
# 注意输出只是**线索不是结论**。以下情况会被误报成"未使用"：
#   - 只在原生侧生效的插件（window_manager、audioplayers 之类）
#   - 只被 build_runner 用的代码生成器（drift_dev、json_serializable）
#   - 通过 flutter 工具链隐式接入的（flutter_lints、integration_test）
# 所以每条都要人工确认再动手。

set -u

repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 1
cd "$repo_root" || exit 1

# 从 pubspec.yaml 抓两段依赖块里的包名：缩进两格、冒号结尾。
# 跳过 sdk: 形式和 path: 形式的本地包。
deps=$(awk '
    /^dependencies:/            { in_block = 1; next }
    /^dev_dependencies:/        { in_block = 1; next }
    /^dependency_overrides:/    { in_block = 0; next }
    /^flutter:/                 { in_block = 0; next }
    /^[a-z_]+:/                 { if ($0 !~ /^(dependencies|dev_dependencies):/) in_block = 0 }
    in_block && /^  [a-z0-9_]+:/ {
        name = $1
        sub(/:$/, "", name)
        print name
    }
' pubspec.yaml)

printf '包名                          import 数  判断\n'
printf -- '----------------------------------------------------\n'

for dep in $deps; do
    # flutter / flutter_test 等 sdk 包不参与
    case "$dep" in
        flutter|flutter_test|flutter_localizations|integration_test) continue ;;
    esac

    count=$(grep -rl "package:$dep/" --include=*.dart lib test integration_test 2>/dev/null | wc -l | tr -d ' ')

    if [ "$count" -eq 0 ]; then
        verdict='零 import ← 待人工确认'
    else
        verdict='在用'
    fi
    printf '%-28s  %8s  %s\n' "$dep" "$count" "$verdict"
done

printf -- '----------------------------------------------------\n'
printf '零 import 不等于可删：原生插件、代码生成器、lint 规则集都会零 import。\n'
