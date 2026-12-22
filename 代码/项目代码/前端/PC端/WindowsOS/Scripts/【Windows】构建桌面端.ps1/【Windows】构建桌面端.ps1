#requires -Version 5.1
# 脚本自述：使用本机.NET 10或以上SDK编译原生WPF桌面端；仅写本工程obj/bin/Dist及公共NuGet缓存。
# 运行提示：先读自述再回车确认；Ctrl+C取消。不安装SDK、不启动服务、不修改系统设置。
$script:ProjectDir = $null
$script:BuildLog = $null
$script:Dotnet = $null
# 展示固定自述，确认前不写文件。
# Keep control sequences out of redirected output and PowerShell information records.
function Test-JobsEnterChoiceColor {
    if ($null -ne [Environment]::GetEnvironmentVariable('NO_COLOR', 'Process') -or
        $env:TERM -ieq 'dumb' -or
        ($env:OS -ne 'Windows_NT' -and -not $env:TERM) -or
        $env:PLAIN_OUTPUT -eq '1' -or $env:IS_SOURCETREE_RUNTIME -eq '1') { return $false }
    if ($Host.Name -cne 'ConsoleHost' -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) {
        return $false
    }
    foreach ($name in [Environment]::GetEnvironmentVariables('Process').Keys) {
        if ($name -match '^(SOURCETREE|SOURCE_TREE)') { return $false }
    }
    return $true
}

function Write-JobsEnterChoiceText {
    param([Parameter(Position=0)][string]$Text, [switch]$NoNewline)
    if (-not (Test-JobsEnterChoiceColor)) {
        if ($Host.Name -ne 'ConsoleHost') {
            Write-Host $Text -NoNewline:$NoNewline
        } elseif ($NoNewline) {
            [Console]::Write($Text)
        } else {
            [Console]::WriteLine($Text)
        }
        return
    }
    $capability = $Host.UI.PSObject.Properties['SupportsVirtualTerminal']
    if ($null -ne $capability -and [bool]$capability.Value) {
        $escape = [string][char]27
        [Console]::Write($escape + '[1;31m' + $Text + $escape + '[0m')
        if (-not $NoNewline) { [Console]::WriteLine() }
    } else {
        Write-Host $Text -ForegroundColor Red -NoNewline:$NoNewline
    }
}

# Read-Host retains its original input mode, cancellation and result type.
function Read-JobsEnterChoiceHost {
    [CmdletBinding()]
    param([Parameter(Position=0)][string]$Prompt, [switch]$AsSecureString, [switch]$MaskInput)
    if ($Host.Name -ne 'ConsoleHost' -or -not $Prompt) {
        return (Read-Host @PSBoundParameters)
    }
    Write-JobsEnterChoiceText ($Prompt + ': ') -NoNewline
    $null = $PSBoundParameters.Remove('Prompt')
    return (Read-Host @PSBoundParameters)
}

function Show-Intro {
    $introStyle = @{}
    if (Test-JobsEnterChoiceColor) {
        $introStyle.ForegroundColor = 'Green'
    }
    Write-Host @introStyle '原生Windows桌面端构建：需要.NET 10或以上SDK；写入本工程Dist，首次下载官方NuGet运行包。'
    Write-Host @introStyle '日志位于系统临时目录RepairDesktop-build.log。'
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { throw '请从可交互终端运行构建入口。' }
    do {
        Write-JobsEnterChoiceText '按回车继续，Ctrl+C 取消。' -NoNewline
        $answer = [Console]::ReadLine()
        if ($null -eq $answer) { throw '输入已结束。' }
    } until ($answer.Length -eq 0)
}
# 确认后解析本工程路径并校验SDK。
function Initialize-Build {
    $script:ErrorActionPreference = 'Stop'
    $script:ProjectDir = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
    $script:BuildLog = Join-Path ([IO.Path]::GetTempPath()) 'RepairDesktop-build.log'
    $script:Dotnet = (Get-Command dotnet -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
    Push-Location -LiteralPath $script:ProjectDir
    try {
        $version = & $script:Dotnet --version
        if ($LASTEXITCODE -ne 0 -or [string]$version -notmatch '^([0-9]+)\.[0-9]+\.[0-9]+' -or [int]$Matches[1] -lt 10) {
            throw '当前项目未找到可运行的 .NET 10 或以上 SDK。'
        }
    } finally { Pop-Location }
}
# 核对工程声明的每项随包资源与实际输出，再生成清单。
function Get-BuildResourceManifest {
    param([string]$ResourceRoot)
    $shared = Join-Path $script:ProjectDir '../原生共享契约'
    $assets = Join-Path $shared 'Assets'
    $contracts = @(Get-ChildItem -LiteralPath $shared -Filter '*.json' -File)
    $images = @(Get-ChildItem -LiteralPath $assets -Filter '*.png' -File)
    $videos = @(Get-ChildItem -LiteralPath $assets -Filter '*.mp4' -File)
    if (-not $contracts.Count -or -not $images.Count -or -not $videos.Count) {
        throw '工程共享资源缺少 JSON 契约、PNG 或 MP4。'
    }
    $resources = @(
        $contracts
        $images
        $videos
        Get-Item -LiteralPath (Join-Path $shared 'Unicode-LICENSE.txt')
        Get-Item -LiteralPath (Join-Path $script:ProjectDir '../../共享组件/Resources/ui-l10n.json')
        Get-Item -LiteralPath (Join-Path $script:ProjectDir '../Web/维修工作台/assets/RepairLogo.png')
    )
    foreach ($source in $resources) {
        $published = Join-Path $ResourceRoot $source.Name
        if ($source.PSIsContainer -or -not (Test-Path -LiteralPath $published -PathType Leaf)) {
            throw "缺少已发布资源：$published"
        }
        $hash = (Get-FileHash -LiteralPath $published -Algorithm SHA256).Hash
        if ($hash -cne (Get-FileHash -LiteralPath $source.FullName -Algorithm SHA256).Hash) {
            throw "已发布资源与工程源文件不一致：$published"
        }
        "$($hash.ToLowerInvariant())  $($source.Name)"
    }
}
# 自包含发布并核验正式入口和随包资源。
function Invoke-Build {
    $projectFile = Join-Path $script:ProjectDir 'RepairDesktop.csproj'
    $outputDir = Join-Path $script:ProjectDir 'Dist/win-x64'
    Push-Location -LiteralPath $script:ProjectDir
    try {
        & $script:Dotnet publish $projectFile -c Release -r win-x64 --self-contained true -o $outputDir -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true *> $script:BuildLog
        $code = $LASTEXITCODE
    } finally { Pop-Location }
    if ($code -ne 0) { Get-Content -LiteralPath $script:BuildLog; throw "构建失败：$code" }
    $program = Join-Path $outputDir 'RepairDesktop.exe'
    if (-not (Test-Path -LiteralPath $program -PathType Leaf) -or (Get-Item -LiteralPath $program).Length -le 0) {
        throw "构建未产出有效入口：$program"
    }
    $resourceManifest = @(Get-BuildResourceManifest (Join-Path $outputDir 'Resources'))
    $sources = @(Get-ChildItem -LiteralPath (Join-Path $script:ProjectDir 'Sources') -Filter '*.cs' -File)
    $sources += Get-Item -LiteralPath $projectFile
    $sourceManifest = foreach ($file in $sources) {
        $relative = $file.FullName.Substring($script:ProjectDir.Length).TrimStart([char[]]'\/')
        "$( (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant() )  $relative"
    }
    $sourceManifest | Set-Content -LiteralPath (Join-Path $outputDir 'SourceManifest.sha256') -Encoding UTF8
    $resourceManifest | Set-Content -LiteralPath (Join-Path $outputDir 'ResourceManifest.sha256') -Encoding UTF8
    $resultStyle = @{}
    if (Test-JobsEnterChoiceColor) { $resultStyle.ForegroundColor = 'Green' }
    Write-Host @resultStyle "已构建并核验资源：$program"
}
# 入口只编排高层流程。
function Main {
    Show-Intro # 展示用途并确认本次构建。
    Initialize-Build # 解析路径与检查工具。
    Invoke-Build # 执行自包含发布。
}
try { Main; exit 0 } catch { [Console]::Error.WriteLine($_.Exception.Message); exit 1 }
