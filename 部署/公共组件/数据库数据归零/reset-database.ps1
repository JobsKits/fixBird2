# 脚本自述：维修平台数据库归零公共组件（Windows）。
# 用 fzf 选择归零方式及备份位置；跳过备份须输入大写 YES。
# 由 Windows 归零入口载入，复用配对部署记录和独占锁。

function Read-ResetDatabaseLine {
    param([string]$Prompt)
    return (Read-JobsConfigChoice $Prompt -AllowBack)
}

function Confirm-ResetDatabaseClear {
    param([string]$Fzf)
    while ($true) {
        $reply = Read-ResetDatabaseLine '跳过备份将永久清空当前调试业务数据。请输入全大写 YES（区分大小写）：'
        if ($reply.Back) { return 'back' }
        $answer = $reply.Answer
        if ($null -eq $answer) { return }
        if ($answer -ceq 'YES') { return 'clear' }
        $retry = Select-UndoChoice $Fzf @('cancel|取消归零（默认）', 'retry|重新输入确认词') '确认未通过 · ↑/↓ 选择 · 回车确认 · ← 返回上一层 · Esc 取消' -ResetMenu
        if ($retry -cne 'retry') { return $retry }
    }
}

function Get-ResetDatabaseDesktop {
    $desktop = [Environment]::GetFolderPath([Environment+SpecialFolder]::DesktopDirectory)
    if (-not $desktop) {
        $desktop = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::UserProfile)) 'Desktop'
    }
    return $desktop
}

function Get-ResetDatabaseBackupRoot {
    param([string]$Entered)
    $entered = $entered.Trim('"').Trim("'")
    if (-not $entered -or -not [IO.Path]::IsPathRooted($entered)) { throw '请输入有效的绝对备份目录。' }
    $root = Resolve-UndoPath $entered
    if ($root -ieq $script:ProjectRoot -or $root.StartsWith($script:ProjectRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw '备份目录不能位于项目源码内。'
    }
    Assert-BackupTarget $root
    $parent = $root
    while ($parent -and -not (Test-Path -LiteralPath $parent)) { $parent = [IO.Path]::GetDirectoryName($parent) }
    if (-not $parent -or -not (Test-Path -LiteralPath $parent -PathType Container)) { throw '备份位置不是目录。' }
    $probePath = Join-Path $parent ('.jobs-backup-write-' + [Guid]::NewGuid().ToString('N'))
    try {
        $probe = [IO.FileStream]::new($probePath, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write,
            [IO.FileShare]::None, 4096, [IO.FileOptions]::DeleteOnClose)
        $probe.Dispose()
    } catch {
        throw ('备份位置不可写：' + $parent + '。' + $_.Exception.Message)
    }
    return $root
}

function Read-ResetDatabasePlan {
    param([string]$Fzf, [switch]$AllowBack)
    $header = if ($AllowBack) { '归零方式 · ↑/↓ 选择 · 回车确认 · ← 回到上一页配置 · Esc 取消' }
        else { '归零方式 · ↑/↓ 选择 · 回车确认 · Esc 或 ← 取消' }
    while ($true) {
        $action = Select-UndoChoice $Fzf @('backup|备份后归零（默认）', 'clear|不备份直接归零（不可恢复）', 'cancel|取消归零') $header -ResetMenu
        if ($action -eq 'back' -and $AllowBack) { return 'back' }
        if ($action -ceq 'clear') {
            $confirmed = Confirm-ResetDatabaseClear $Fzf
            if ($confirmed -ceq 'back') { continue }
            if ($confirmed -ceq 'clear') { return @{ BackupRoot = $null } }
            return
        }
        if ($action -cne 'backup') { return }
        $desktop = Get-ResetDatabaseDesktop
        while ($true) {
            $location = Select-UndoChoice $Fzf @("desktop|系统桌面（默认：$desktop）", 'custom|自定义备份目录', 'cancel|取消归零') '备份位置 · ↑/↓ 选择 · 回车确认 · ← 返回上一层 · Esc 取消' -ResetMenu
            if ($location -ceq 'back') { break }
            if ($location -ceq 'desktop') {
                if (-not (Test-Path -LiteralPath $desktop -PathType Container)) {
                    Write-Warning '系统桌面目录不存在，请另选备份位置。'
                    continue
                }
                $entered = $desktop
            } elseif ($location -ceq 'custom') {
                $reply = Read-ResetDatabaseLine '输入或拖入自定义备份目录（回车返回备份位置）：'
                if ($reply.Back) { continue }
                $entered = $reply.Answer
                if ($null -eq $entered) { return }
                if ($entered -ceq '') { continue }
            } else { return }
            try { return @{ BackupRoot = Get-ResetDatabaseBackupRoot $entered } }
            catch { Write-Warning ($_.Exception.Message + ' 请另选备份位置。') }
        }
    }
}

function Assert-ResetDatabaseSelection {
    param([string]$Configuration, [string]$Binary, [switch]$AllowRunning, [string]$PostgresDsnDigest)
    if (-not $script:Receipt -or (-not $script:Receipt.finalized -and
        (-not $AllowRunning -or $script:Receipt.PSObject.Properties.Name -notcontains 'runner')) -or
        $script:Receipt.PSObject.Properties.Name -contains 'undo' -or
        $script:Receipt.binary -cne $Binary -or ($script:Receipt.config | ConvertTo-Json -Compress) -cne $Configuration) {
        throw '部署记录已变化或正在反部署，保留数据。'
    }
    if ($script:Receipt.config.WB_STORAGE_MODE -ceq 'postgres' -and (Get-RecordedPostgresDsnDigest) -ine $PostgresDsnDigest) {
        throw 'PostgreSQL 连接登记在确认期间变化，请重新选择。'
    }
}

function Get-ResetDatabaseExecutionPlan {
    param([string]$Fzf, [switch]$AllowBack)
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { throw '数据库归零需要交互终端。' }
    if (-not $script:Receipt -or -not $script:Receipt.binary -or
        (-not $script:Receipt.finalized -and $script:Receipt.PSObject.Properties.Name -notcontains 'runner')) {
        throw '未找到完整的部署登记记录或可核验入口。'
    }
    if ($script:Receipt.PSObject.Properties.Name -contains 'undo') { throw '此部署正在反部署，请先处理其恢复记录。' }

    $introStyle = @{}
    if (Test-JobsEnterChoiceColor) { $introStyle.ForegroundColor = 'Green' }
    Write-Host @introStyle '================ 维修平台数据库数据归零 ================'
    Write-Host @introStyle ('运行目录：' + $script:RuntimeRoot)
    Write-Host @introStyle ('数据目录：' + $script:Receipt.config.WB_DATA_DIR)
    Write-Host @introStyle ('存储模式：' + $(if ($script:Receipt.config.WB_STORAGE_MODE -eq 'postgres') { 'PostgreSQL 19' } elseif ($script:Receipt.config.WB_TIDB_DSN) { 'tidb' } else { 'file' }))
    Write-Host @introStyle '仅清零该实例的业务快照，保留部署和密钥。选定后停止对应服务，完成后重新部署可启动。Esc 或 Ctrl+C 取消。'
    $configuration = $script:Receipt.config | ConvertTo-Json -Compress
    $binary = $script:Receipt.binary
    $digestProperty = $script:Receipt.PSObject.Properties['postgresDsnSHA256']
    $postgresDsnDigest = if ($digestProperty) { [string]$digestProperty.Value } else { '' }
    if (-not $Fzf) { $Fzf = Find-UndoFzf }
    $plan = Read-ResetDatabasePlan $fzf -AllowBack:$AllowBack
    if ($plan -eq 'back') { return 'back' }
    if (-not $plan) { return }
    $plan.Configuration = $configuration
    $plan.Binary = $binary
    $plan.PostgresDsnDigest = $postgresDsnDigest
    return $plan
}

function Invoke-ResetDatabase {
    if ($ExpectedResetReceiptHash) {
        $receipt = Join-Path $script:ReceiptDirectory 'receipt.json'
        if ((Get-FileHash -LiteralPath $receipt -Algorithm SHA256).Hash -cne $ExpectedResetReceiptHash) { throw '部署原点已变化，保留旧数据。' }
    }
    $plan = Get-ResetDatabaseExecutionPlan
    if (-not $plan) { return }
    try {
        Read-UndoReceipt
        Assert-ResetDatabaseSelection $plan.Configuration $plan.Binary -AllowRunning -PostgresDsnDigest $plan['PostgresDsnDigest']
        Assert-RecordedPostgresDsn
        Stop-RecordedProcesses
        Lock-UndoOperation
        Test-UndoArtifacts
        Invoke-LockedResetDatabase $plan
    } finally {
        if ($script:UndoLock) {
            $script:UndoLock.Dispose()
            $script:UndoLock = $null
        }
    }
}

function Invoke-ResetDatabaseGo {
    param([string]$Go, [string]$Arguments, [hashtable]$Environment, [string]$Source)
    $building = [bool]$Source
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $Go
    $info.Arguments = $Arguments
    if ($building) { $info.WorkingDirectory = $Source }
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    foreach ($name in $Environment.Keys) {
        if ($null -eq $Environment[$name]) { $info.EnvironmentVariables.Remove($name) }
        else { $info.EnvironmentVariables[$name] = $Environment[$name] }
    }
    $process = New-Object Diagnostics.Process
    $process.StartInfo = $info
    $started = $false
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $nextUpdate = 10
    try {
        if (-not $process.Start()) { return }
        $started = $true
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        while (-not $process.WaitForExit(250)) {
            if (-not $building -and $clock.Elapsed.TotalSeconds -ge 8) { return }
            if ($clock.Elapsed.TotalSeconds -ge $nextUpdate) {
                Write-Host "正在构建归零工具｜已用 ${nextUpdate} 秒。"
                $nextUpdate += 10
            }
        }
        $output = $stdout.GetAwaiter().GetResult()
        $null = $stderr.GetAwaiter().GetResult()
        return @{ Code = $process.ExitCode; Text = $output.Trim() }
    } catch [ComponentModel.Win32Exception] {
        if ($building) { throw '无法启动 Go 进行归零工具构建，已保留数据。' }
    } finally {
        try {
            if ($started -and -not $process.HasExited) {
                if ($building -and [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
                    & (Join-Path ([Environment]::SystemDirectory) 'taskkill.exe') '/PID' ([string]$process.Id) '/T' '/F' *> $null
                }
                if (-not $process.HasExited) { $process.Kill() }
                if (-not $process.WaitForExit(5000)) { throw '未能停止本次 Go 构建。' }
            }
        } finally { $process.Dispose() }
    }
}

# 仅保留出口地区，不输出公网 IP。沿用当前进程已有代理。
function Get-JobsPublicRegion([string]$Curl) {
    if ($env:JOBS_DOWNLOAD_REGION) {
        $requested = $env:JOBS_DOWNLOAD_REGION.ToUpperInvariant()
        if ($requested -in @('CN','OVERSEAS')) { return $requested }
        return 'unknown'
    }
    if (!$Curl) { return 'unknown' }
    try {
        $lines = @(& $Curl -q -sf --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 'https://www.cloudflare.com/cdn-cgi/trace' 2>$null | Where-Object { $_ -clike 'loc=*' })
        if ($LASTEXITCODE -eq 0 -and $lines.Count -eq 1 -and $lines[0] -cmatch '^loc=([A-Z]{2})$' -and $Matches[1] -cne 'XX') { return $Matches[1] }
    } catch [Management.Automation.PipelineStoppedException] { throw }
      catch [OperationCanceledException] { throw }
      catch {}
    return 'unknown'
}

# 仅明确大陆可自动使用大陆镜像。镜像持续低速时按实际传输速率选路。
function Get-JobsPublicOrder([string]$Region, [string]$Official, [string]$Mirror, [long]$DirectRate, [long]$MirrorRate) {
    if ($Region -cne 'CN' -or $MirrorRate -le 0) { return $Official }
    if ($MirrorRate -ge 131072 -or $MirrorRate -gt $DirectRate) { return $Mirror, $Official }
    return $Official, $Mirror
}

# 上轮下载失败后，不能把旧出口选出的大陆地址带到新网络。
function Test-JobsMainlandRetry {
    if (![Environment]::SystemDirectory) { return $false }
    $curl = Join-Path ([Environment]::SystemDirectory) 'curl.exe'
    return [IO.File]::Exists($curl) -and (Get-JobsPublicRegion $curl) -ceq 'CN'
}

# 只认可目标文件开头 64 KiB 的 HTTPS 206 响应。拒绝登录页、HTML 拦截、忽略 Range 的大文件。
function Measure-JobsArchiveRate([string]$Curl, [string]$Url) {
    $file = [IO.Path]::GetTempFileName()
    try {
        $stats = & $Curl -q -sfL --proto '=https' --proto-redir '=https' --connect-timeout 2 --max-time 4 --range 0-65535 --max-filesize 65536 --output $file --write-out '%{http_code} %{speed_download}' $Url 2>$null
        if ($LASTEXITCODE -ne 0 -or $stats -notmatch '^206 ([0-9]+)(?:\.[0-9]+)?$') { return 0 }
        $rate = [long]$Matches[1]
        $body = [IO.File]::ReadAllBytes($file)
        if ($body.Length -ne 65536) { return 0 }
        if ($Url.EndsWith('.exe')) {
            if ($body[0] -ne 77 -or $body[1] -ne 90) { return 0 }
        } elseif ([BitConverter]::ToUInt32($body,0) -ne 0x04034b50) { return 0 }
        return $rate
    } catch [Management.Automation.PipelineStoppedException] { throw }
      catch [OperationCanceledException] { throw }
      catch { return 0 }
    finally { [IO.File]::Delete($file) }
}

# 只重排已锁定版本和摘要的公开归档。私有地址、非标准参数和其他发布站保持原样。
function Get-JobsArchiveRoutes([string]$Url, [string]$Sha256) {
    if ($Sha256 -notmatch '^[A-Fa-f0-9]{64}$') { return $Url }
    if ($Url -cmatch '^https://go\.dev/dl/(go[0-9]+\.[0-9]+\.[0-9]+\.windows-(?:amd64|arm64)\.zip)$') {
        $other = 'https://mirrors.aliyun.com/golang/' + $Matches[1]
    } elseif ($Url -cmatch '^https://nodejs\.org/dist/(v[0-9]+\.[0-9]+\.[0-9]+/(?:win-(?:x64|arm64)/node\.exe|node-v[0-9]+\.[0-9]+\.[0-9]+-win-(?:x64|arm64)\.zip))$') {
        $other = 'https://cdn.npmmirror.com/binaries/node/' + $Matches[1]
    } else { return $Url }
    if (![Environment]::SystemDirectory) { return $Url }
    $curl = Join-Path ([Environment]::SystemDirectory) 'curl.exe'
    if (![IO.File]::Exists($curl)) { return $Url }
    $region = Get-JobsPublicRegion $curl
    $directRate = Measure-JobsArchiveRate $curl $Url
    if ($region -cne 'CN') { return $Url }
    $mirrorRate = Measure-JobsArchiveRate $curl $other
    if (!$mirrorRate) { return $Url }
    return Get-JobsPublicOrder $region $Url $other $directRate $mirrorRate
}

function Get-LockedResetDatabaseGo {
    param([string]$Directory, [string]$Architecture, [version]$Minimum)
    $manifest = Join-Path $script:ProjectRoot '部署\deploy-tools.lock.tsv'
    Assert-NoReparsePoint $manifest
    $assets = @(Import-Csv -LiteralPath $manifest -Delimiter "`t" | Where-Object {
        $_.tool -ceq 'go' -and $_.os -ceq 'windows' -and $_.arch -ceq $Architecture
    })
    if ($assets.Count -ne 1) { throw '归零工具要求唯一匹配的 Windows Go 下载记录。' }
    $asset = $assets[0]
    $filename = "go$($asset.version).windows-$Architecture.zip"
    if ($asset.kind -cne 'zip' -or $asset.version -notmatch '^\d+\.\d+\.\d+$' -or
        [version]$asset.version -lt $Minimum -or $asset.filename -cne $filename -or
        $asset.url -cne ('https://go.dev/dl/' + $filename) -or $asset.sha256 -notmatch '^[A-Fa-f0-9]{64}$') {
        throw '归零工具的 Go 来源、版本或摘要记录无效，已保留数据。'
    }
    $zip = Join-Path $Directory $filename
    Write-Host "未找到现成的 Go，正在下载归零专用 Go $($asset.version) 并校验 SHA-256。"
    $previousProgress = $ProgressPreference
    $previousTls = [Net.ServicePointManager]::SecurityProtocol
    try {
        $ProgressPreference = 'SilentlyContinue'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $routes = @(Get-JobsArchiveRoutes $asset.url $asset.sha256)
        for ($i = 0; $i -lt $routes.Count; $i++) {
            if ($i -gt 0 -and $routes[$i] -cne $asset.url -and !(Test-JobsMainlandRetry)) { $routes[$i] = $asset.url }
            try {
                Write-Host ('归零工具 Go 下载来源｜' + $routes[$i])
                Invoke-WebRequest -Uri $routes[$i] -OutFile $zip -UseBasicParsing -TimeoutSec 120
                break
            } catch [Management.Automation.PipelineStoppedException] { throw }
              catch [OperationCanceledException] { throw }
              catch {
                if ($i + 1 -ge $routes.Count -or $_.Exception -is [UnauthorizedAccessException] -or $_.Exception -is [IO.IOException]) { throw }
            }
        }
    } catch {
        throw '归零专用 Go 下载失败，已保留数据。'
    } finally {
        $ProgressPreference = $previousProgress
        [Net.ServicePointManager]::SecurityProtocol = $previousTls
    }
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $asset.sha256) {
        throw '归零专用 Go 下载摘要不匹配，已保留数据。'
    }
    Expand-Archive -LiteralPath $zip -DestinationPath $Directory
    return (Join-Path $Directory 'go\bin\go.exe')
}

function Find-ResetDatabaseGo {
    param([hashtable]$Environment, [version]$Minimum, [string]$Directory)
    $native = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    $arch = switch ($native) {
        'AMD64' { 'amd64' }
        'ARM64' { 'arm64' }
        default { throw '无法识别用于归零构建的 Windows 原生架构。' }
    }
    if ($env:GO_BIN) {
        $candidates = @(Resolve-UndoPath $env:GO_BIN)
    } else {
        $candidates = @(Get-Command go.exe -CommandType Application -All -ErrorAction SilentlyContinue |
            Select-Object -ExpandProperty Source)
        $environmentRoot = [IO.Directory]::GetParent($script:ExpectedCache).Parent.Parent.FullName
        foreach ($base in @((Join-Path $environmentRoot 'Go'), (Join-Path $script:ExpectedCache 'Tools\Go'))) {
            if (-not (Test-Path -LiteralPath $base -PathType Container)) { continue }
            Assert-NoReparsePoint $base
            foreach ($versionRoot in @(Get-ChildItem -LiteralPath $base -Directory -Filter 'go*' | Sort-Object Name -Descending)) {
                $toolRoot = Join-Path $versionRoot.FullName ("Windows-$arch")
                $candidate = Join-Path $toolRoot 'go\bin\go.exe'
                if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) { continue }
                Assert-NoReparsePoint $candidate
                $stamp = Join-Path $toolRoot 'executable.sha256'
                if (Test-Path -LiteralPath $stamp -PathType Leaf) {
                    Assert-NoReparsePoint $stamp
                    if ([IO.File]::ReadAllText($stamp).Trim() -ine (Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash) { continue }
                }
                $candidates += $candidate
            }
        }
    }
    foreach ($candidate in $candidates) {
        if (-not (Test-Path -LiteralPath $candidate -PathType Leaf) -or [IO.Path]::GetExtension($candidate) -ine '.exe') { continue }
        Assert-NoReparsePoint $candidate
        $probe = Invoke-ResetDatabaseGo $candidate 'version' $Environment
        if ($probe -and $probe.Code -eq 0 -and $probe.Text -match "^go version go(\d+\.\d+\.\d+) windows/$arch$" -and
            [version]$Matches[1] -ge $Minimum) {
            return $candidate
        }
    }
    if ($env:GO_BIN) { throw "GO_BIN 指定的 Go 与 Windows 原生架构不匹配或不满足最低版本 $Minimum，已保留数据。" }
    $downloaded = Get-LockedResetDatabaseGo $Directory $arch $Minimum
    Assert-NoReparsePoint $downloaded
    $probe = Invoke-ResetDatabaseGo $downloaded 'version' $Environment
    if (-not $probe -or $probe.Code -ne 0 -or $probe.Text -notmatch "^go version go(\d+\.\d+\.\d+) windows/$arch$" -or
        [version]$Matches[1] -lt $Minimum) { throw '归零专用 Go 未通过原生架构或版本检查，已保留数据。' }
    return $downloaded
}

function Build-ResetDatabaseExecutable {
    param([string]$Directory)
    $source = Join-Path $script:ProjectRoot '代码\项目代码\后端\后端代码'
    $sourceMod = Join-Path $source 'go.mod'
    $sourceSum = Join-Path $source 'go.sum'
    Assert-NoReparsePoint $sourceMod
    Assert-NoReparsePoint $sourceSum
    $directive = Select-String -LiteralPath $sourceMod -Pattern '^go (\d+\.\d+\.\d+)\s*$' | Select-Object -First 1
    if (-not $directive) { throw '当前源码缺少有效的 Go 最低版本，已保留数据。' }

    $module = Join-Path $Directory 'module.mod'
    $binary = Join-Path $Directory 'workbench.exe'
    Copy-Item -LiteralPath $sourceMod -Destination $module
    Copy-Item -LiteralPath $sourceSum -Destination (Join-Path $Directory 'module.sum')
    $environment = @{
        GOENV = 'off'; GOFLAGS = $null; GOOS = $null; GOARCH = $null; GOROOT = $null
        GOTOOLCHAIN = 'local'; GOWORK = 'off'; CGO_ENABLED = '0'; GOTELEMETRY = 'off'
        GOCACHE = Join-Path $Directory 'build'
        GOPATH = Join-Path $Directory 'gopath'
        GOMODCACHE = Join-Path $Directory 'modules'
        GOTMPDIR = $Directory
    }
    $go = Find-ResetDatabaseGo $environment ([version]$directive.Matches[0].Groups[1].Value) $Directory
    Write-Host '旧后端不支持文件归零，正在从当前源码构建临时归零工具。'
    $result = Invoke-ResetDatabaseGo $go ('build -mod=readonly -buildvcs=false "-modfile=' + $module + '" -o "' + $binary + '" ./cmd/workbench') $environment $source
    if (-not $result -or $result.Code -ne 0 -or -not (Test-Path -LiteralPath $binary -PathType Leaf)) {
        throw '临时归零工具构建失败；请核对 Go 与依赖源，已保留数据。'
    }
    Assert-NoReparsePoint $binary
    return $binary
}

# 独立入口和反部署共用同一维护锁下的备份及归零实现。
function Invoke-LockedResetDatabase {
    param([hashtable]$Plan)
    $resultStyle = @{}
    if (Test-JobsEnterChoiceColor) { $resultStyle.ForegroundColor = 'Green' }
    Assert-ResetDatabaseSelection $Plan.Configuration $Plan.Binary -PostgresDsnDigest $Plan['PostgresDsnDigest']
    $config = $script:Receipt.config
    Assert-NoActiveDataWriter $config.WB_DATA_DIR
    $temporary = $null
    $executable = $null
    try {
        $arguments = @('-clear-storage','-confirm-clear-storage')
        if (-not $config.WB_TIDB_DSN -and $config.WB_STORAGE_MODE -ne 'postgres') {
            $snapshot = Join-Path $config.WB_DATA_DIR 'snapshot.enc'
            if (-not (Test-Path -LiteralPath $snapshot)) { Write-Host '当前文件存储没有业务快照，无需归零。'; return }
            Assert-NoReparsePoint $snapshot
            $helpText = Invoke-UndoStorageCommand @('-help') -CaptureOutput
            if ($helpText -cnotmatch '(?m)^\s*-reset-file-storage(?:\s|$)') {
                $directory = Join-Path ([IO.Path]::GetTempPath()) ('jobs-repair-reset-' + [Guid]::NewGuid().ToString('N'))
                Assert-NoReparsePoint $directory
                $null = New-Item -ItemType Directory -Path $directory
                $temporary = $directory
                Protect-PrivateDirectory $temporary
                $executable = Build-ResetDatabaseExecutable $temporary
                $helpText = Invoke-UndoStorageCommand @('-help') -CaptureOutput -Executable $executable
                if ($helpText -cnotmatch '(?m)^\s*-reset-file-storage(?:\s|$)') {
                    throw '临时后端缺少文件归零能力，已保留数据。'
                }
            }
            $arguments = @('-reset-file-storage','-confirm-clear-storage')
        }
        if ($Plan.BackupRoot) {
            Backup-UndoData -DatabaseResetRoot $Plan.BackupRoot -StorageExecutable $executable
            Write-Host @resultStyle ('已验证备份：' + $script:BackupDirectory)
            $arguments += @('-clear-storage-backup',(Join-Path $script:BackupDirectory 'database.wbbak'))
        }
        Invoke-UndoStorageCommand $arguments -Executable $executable
        Write-Host @resultStyle '当前实例的业务快照已归零。重新部署可启动服务。'
    } finally {
        if ($temporary) { Remove-Item -LiteralPath $temporary -Recurse -Force }
    }
}
