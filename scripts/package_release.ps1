<#
.SYNOPSIS
    把 Release 产物打成可分发的 zip。

.DESCRIPTION
    flutter build windows 的输出目录会混入本机运行痕迹：应用把资料库建在
    产物目录的 data\legado.db、临时阅读进度和 logs\。
    直接压缩会把开发机的阅读记录、书源和绝对路径一起发出去。

    本脚本从产物目录复制一份干净的副本再压缩，不改动原目录，因此可以反复运行。

.PARAMETER Configuration
    要打包的构建配置，默认 Release。Debug 产物不适合分发。

.PARAMETER OutputDir
    zip 的输出目录，默认仓库根的 dist\。

.EXAMPLE
    flutter build windows --release
    pwsh -File scripts\package_release.ps1
#>
[CmdletBinding()]
param(
    [ValidateSet('Release', 'Debug')]
    [string]$Configuration = 'Release',
    [string]$OutputDir = 'dist'
)

$ErrorActionPreference = 'Stop'

# 仓库根目录：本脚本位于 scripts\ 下。
$repoRoot = Split-Path -Parent $PSScriptRoot
Set-Location $repoRoot

$buildDir = Join-Path $repoRoot "build\windows\x64\runner\$Configuration"
if (-not (Test-Path $buildDir)) {
    throw "找不到产物目录 $buildDir，请先运行 flutter build windows --$($Configuration.ToLower())"
}

$exePath = Join-Path $buildDir 'legado_windows.exe'
if (-not (Test-Path $exePath)) {
    throw "找不到 legado_windows.exe，产物目录不完整"
}

# 版本号以产物内嵌的为准，而不是读 pubspec.yaml —— 这样 zip 名字必然和用户
# 在「关于」页看到的一致，避免改了 pubspec 但忘记重新编译就打包。
$version = (Get-Item $exePath).VersionInfo.FileVersion
if ([string]::IsNullOrWhiteSpace($version)) {
    throw "无法读取 exe 的版本号"
}
Write-Host "产物版本: $version" -ForegroundColor Cyan

$pubspecVersion = (Select-String -Path (Join-Path $repoRoot 'pubspec.yaml') `
    -Pattern '^version:\s*(.+)$').Matches[0].Groups[1].Value.Trim()
if ($version -ne $pubspecVersion) {
    Write-Warning "产物版本 $version 与 pubspec.yaml 的 $pubspecVersion 不一致；产物可能是旧的，建议重新编译后再打包。"
}

# ── 需要排除的运行痕迹与无关产物 ──────────────────────────────────────
# 应用把可写数据放在「当前工作目录」下（见 lib/utils/path_utils.dart：
# projectRoot = Directory.current.path），所以在产物目录里双击运行过一次，
# 就会留下这些东西：
#   data\legado.db          公共资料库：书架、书源、阅读进度、Cookie
#   data\legado_private.db  隐私模式资料库
#   book_cache\             章节正文与封面缓存（private\ 是隐私模式的）
#   logs\                   运行日志，含开发机的绝对路径
# legado_overlay_poc.exe 是 LyricsOverlay 使用的运行依赖，必须保留。
# 根 native_assets.json 是带构建机绝对路径的旧构建中间文件；实际运行使用
# data/flutter_assets/NativeAssetsManifest.json，不排除该资源。
$excludeFiles = @(
    'native_assets.json'
)
$excludeDirs = @(
    'logs',
    'book_cache'
)
$excludeExtensions = @('.pdb', '.lib', '.exp', '.ilk')
# data\ 不能整个删（里面有 app.so、icudtl.dat、flutter_assets）。
$excludeDataFiles = @(
    'legado.db', 'legado.db-wal', 'legado.db-shm',
    'legado_private.db', 'legado_private.db-wal', 'legado_private.db-shm',
    'temp_progress.json', 'temp_progress_private.json'
)

$stageRoot = Join-Path ([System.IO.Path]::GetTempPath()) "legado-pkg-$([guid]::NewGuid().ToString('N').Substring(0,8))"
$stageDir = Join-Path $stageRoot 'legado-windows'
New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

try {
    Write-Host '复制产物到临时目录…' -ForegroundColor Cyan
    Copy-Item -Path (Join-Path $buildDir '*') -Destination $stageDir -Recurse -Force

    # 清理运行痕迹
    foreach ($dir in $excludeDirs) {
        $target = Join-Path $stageDir $dir
        if (Test-Path $target) {
            Remove-Item $target -Recurse -Force
            Write-Host "  移除目录 $dir" -ForegroundColor DarkGray
        }
    }
    foreach ($file in $excludeFiles) {
        $target = Join-Path $stageDir $file
        if (Test-Path $target) {
            Remove-Item $target -Force
            Write-Host "  移除文件 $file" -ForegroundColor DarkGray
        }
    }
    foreach ($dbFile in $excludeDataFiles) {
        $target = Join-Path $stageDir "data\$dbFile"
        if (Test-Path $target) {
            Remove-Item $target -Force
            Write-Host "  移除用户数据 data\$dbFile（程序首次启动会自建）" -ForegroundColor DarkGray
        }
    }
    Get-ChildItem -Path $stageDir -Recurse -File |
        Where-Object { $excludeExtensions -contains $_.Extension.ToLower() } |
        ForEach-Object {
            Write-Host "  移除 $($_.Name)" -ForegroundColor DarkGray
            Remove-Item $_.FullName -Force
        }

    # 许可与说明随包分发
    foreach ($doc in @('LICENSE', 'NOTICE', 'THIRD_PARTY_NOTICES.md', 'README.md')) {
        $src = Join-Path $repoRoot $doc
        if (Test-Path $src) {
            Copy-Item $src -Destination $stageDir -Force
            Write-Host "  加入 $doc" -ForegroundColor DarkGray
        }
    }

    # ── 打包前自检：确认没有残留敏感内容 ─────────────────────────────
    # 自检按「白名单之外一律报错」来做，而不是逐一枚举已知的坏东西：
    # 上一版只查了 .db 和 .log 后缀，结果漏掉了空的 book_cache\ 目录。
    # 顶层只应出现产物文件和随包分发的文档，多出来的一律拦下。
    Write-Host '自检…' -ForegroundColor Cyan
    $leaks = @()

    $allowedTopLevel = @(
        'legado_windows.exe', 'legado_overlay_poc.exe', 'data',
        'LICENSE', 'NOTICE', 'THIRD_PARTY_NOTICES.md', 'README.md'
    )
    Get-ChildItem -Path $stageDir | ForEach-Object {
        if ($_.Extension -eq '.dll') { return }
        if ($allowedTopLevel -contains $_.Name) { return }
        $leaks += "顶层多出 $($_.Name)（不在分发白名单里）"
    }

    # data 的直属项也必须是运行资源，未知用户文件不能跟着整个 data 目录放行。
    Get-ChildItem -LiteralPath (Join-Path $stageDir 'data') | ForEach-Object {
        if ($_.Name -in @('app.so', 'icudtl.dat', 'flutter_assets')) { return }
        $leaks += "data 下多出 $($_.Name)（不在分发白名单里）"
    }

    $requiredFiles = @(
        'legado_windows.exe', 'legado_overlay_poc.exe', 'flutter_windows.dll',
        'data\icudtl.dat', 'data\flutter_assets\AssetManifest.bin',
        'data\flutter_assets\FontManifest.json',
        'data\flutter_assets\NativeAssetsManifest.json'
    )
    if ($Configuration -eq 'Release') { $requiredFiles += 'data\app.so' }
    foreach ($required in $requiredFiles) {
        if (-not (Test-Path -LiteralPath (Join-Path $stageDir $required) -PathType Leaf)) {
            throw "产物不完整，缺少运行文件 $required"
        }
    }

    # 任何形态的资料库、日志、缓存内容都不该在包里。
    $strayPatterns = @(
        '*.db', '*.db-wal', '*.db-shm', '*.log', '*.pdb',
        'temp_progress.json', 'temp_progress_private.json'
    )
    $stray = Get-ChildItem -Path $stageDir -Recurse -File -Include $strayPatterns -ErrorAction SilentlyContinue
    foreach ($f in $stray) {
        $leaks += "残留数据文件 $($f.FullName.Substring($stageDir.Length + 1))"
    }

    if ($leaks.Count -gt 0) {
        throw "自检失败，未打包：`n  " + ($leaks -join "`n  ")
    }
    Write-Host '  顶层内容符合白名单，无资料库/日志/缓存/调试符号残留' -ForegroundColor Green

    # ── 压缩 ─────────────────────────────────────────────────────────
    $outAbs = if ([System.IO.Path]::IsPathRooted($OutputDir)) { $OutputDir } else { Join-Path $repoRoot $OutputDir }
    New-Item -ItemType Directory -Path $outAbs -Force | Out-Null
    # zip 名里的 + 对部分下载器不友好，换成 -
    $safeVersion = $version.Replace('+', '-')
    $zipPath = Join-Path $outAbs "legado-windows-$safeVersion-x64.zip"
    if (Test-Path $zipPath) { Remove-Item $zipPath -Force }

    Write-Host '压缩…' -ForegroundColor Cyan
    Compress-Archive -Path $stageDir -DestinationPath $zipPath -CompressionLevel Optimal

    # 直接用 .NET 算哈希：某些精简过的 PowerShell 环境里
    # Microsoft.PowerShell.Utility 的 Get-FileHash 不可用。
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    try {
        $stream = [System.IO.File]::OpenRead($zipPath)
        try {
            $sha = ($sha256.ComputeHash($stream) | ForEach-Object { $_.ToString('x2') }) -join ''
        }
        finally { $stream.Dispose() }
    }
    finally { $sha256.Dispose() }
    $sha = $sha.ToUpperInvariant()
    $sizeMb = [math]::Round((Get-Item $zipPath).Length / 1MB, 1)

    Write-Host ''
    Write-Host "✓ $zipPath" -ForegroundColor Green
    Write-Host "  版本 $version   大小 ${sizeMb} MB"
    Write-Host "  SHA256 $sha"
    Write-Host ''
    Write-Host '发布时把上面的 SHA256 附在 Release 说明里，便于用户校验。' -ForegroundColor DarkGray
}
catch {
    # 明确写回非零退出码：powershell.exe -File 在脚本抛异常时仍可能返回 0，
    # CI 会把打包失败当成功。
    Write-Host ''
    Write-Host "打包失败：$($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
finally {
    if (Test-Path $stageRoot) {
        Remove-Item $stageRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
