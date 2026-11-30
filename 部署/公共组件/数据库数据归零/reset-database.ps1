# 脚本自述：维修平台数据库归零公共组件（Windows）。
# 用 fzf 选择归零方式及备份位置；跳过备份须输入大写 YES。
# 由 Windows 归零入口载入，复用配对部署记录和独占锁。

function Read-ResetDatabaseLine {
    param([string]$Prompt)
    Write-JobsEnterChoiceText $Prompt -NoNewline
    return [Console]::ReadLine()
}

function Confirm-ResetDatabaseClear {
    param([string]$Fzf)
    while ($true) {
        $answer = Read-ResetDatabaseLine '跳过备份将永久清空当前调试业务数据。请输入全大写 YES（区分大小写）：'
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
    param([string]$Fzf)
    while ($true) {
        $action = Select-UndoChoice $Fzf @('backup|备份后归零（默认）', 'clear|不备份直接归零（不可恢复）', 'cancel|取消归零') '归零方式 · ↑/↓ 选择 · 回车确认 · Esc 或 ← 取消' -ResetMenu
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
                $entered = Read-ResetDatabaseLine '输入或拖入自定义备份目录（回车返回备份位置）：'
                if ($null -eq $entered) { return }
                if ($entered -ceq '') { continue }
            } else { return }
            try { return @{ BackupRoot = Get-ResetDatabaseBackupRoot $entered } }
            catch { Write-Warning ($_.Exception.Message + ' 请另选备份位置。') }
        }
    }
}

function Assert-ResetDatabaseSelection {
    param([string]$Configuration, [string]$Binary, [switch]$AllowRunning)
    if (-not $script:Receipt -or (-not $script:Receipt.finalized -and
        (-not $AllowRunning -or $script:Receipt.PSObject.Properties.Name -notcontains 'runner')) -or
        $script:Receipt.PSObject.Properties.Name -contains 'undo' -or
        $script:Receipt.binary -cne $Binary -or ($script:Receipt.config | ConvertTo-Json -Compress) -cne $Configuration) {
        throw '部署记录已变化或正在反部署，保留数据。'
    }
}

function Get-ResetDatabaseExecutionPlan {
    param([string]$Fzf)
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { throw '数据库归零需要交互终端。' }
    if (-not $script:Receipt -or -not $script:Receipt.binary -or
        (-not $script:Receipt.finalized -and $script:Receipt.PSObject.Properties.Name -notcontains 'runner')) {
        throw '未找到完整的部署登记记录或可核验入口。'
    }
    if ($script:Receipt.PSObject.Properties.Name -contains 'undo') { throw '此部署正在反部署，请先处理其恢复记录。' }

    Write-Host '================ 维修平台数据库数据归零 ================'
    Write-Host ('运行目录：' + $script:RuntimeRoot)
    Write-Host ('数据目录：' + $script:Receipt.config.WB_DATA_DIR)
    Write-Host ('存储模式：' + $(if ($script:Receipt.config.WB_TIDB_DSN) { 'tidb' } else { 'file' }))
    Write-Host '仅清零该实例的业务快照，保留部署和密钥。选定后停止对应服务，完成后重新部署可启动。Esc 或 Ctrl+C 取消。'
    $configuration = $script:Receipt.config | ConvertTo-Json -Compress
    $binary = $script:Receipt.binary
    if (-not $Fzf) { $Fzf = Find-UndoFzf }
    $plan = Read-ResetDatabasePlan $fzf
    if (-not $plan) { return }
    $plan.Configuration = $configuration
    $plan.Binary = $binary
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
        Assert-ResetDatabaseSelection $plan.Configuration $plan.Binary -AllowRunning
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

# 独立入口和反部署共用同一维护锁下的备份及归零实现。
function Invoke-LockedResetDatabase {
    param([hashtable]$Plan)
    Assert-ResetDatabaseSelection $Plan.Configuration $Plan.Binary
    $config = $script:Receipt.config
    Assert-NoActiveDataWriter $config.WB_DATA_DIR
    $arguments = @('-clear-storage','-confirm-clear-storage')
    if (-not $config.WB_TIDB_DSN) {
        $snapshot = Join-Path $config.WB_DATA_DIR 'snapshot.enc'
        if (-not (Test-Path -LiteralPath $snapshot)) { Write-Host '当前文件存储没有业务快照，无需归零。'; return }
        Assert-NoReparsePoint $snapshot
        $helpText = Invoke-UndoStorageCommand @('-help') -CaptureOutput
        if ($helpText -cnotmatch '-reset-file-storage') { throw '当前后端程序早于本地数据库归零功能，请用当前版本重新部署后再试。' }
        $arguments = @('-reset-file-storage','-confirm-clear-storage')
    }
    if ($Plan.BackupRoot) {
        Backup-UndoData -DatabaseResetRoot $Plan.BackupRoot
        Write-Host ('已验证备份：' + $script:BackupDirectory)
        $arguments += @('-clear-storage-backup',(Join-Path $script:BackupDirectory 'database.wbbak'))
    }
    Invoke-UndoStorageCommand $arguments
    Write-Host '当前实例的业务快照已归零。重新部署可启动服务。'
}
