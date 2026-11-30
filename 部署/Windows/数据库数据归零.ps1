# 脚本自述：维修平台数据库数据归零（Windows）。
# 用 fzf 选择归零方式及备份位置，默认桌面备份；跳过备份须输入全大写 YES。
# 使用登记的部署实例。备份与归零细节见本系统部署说明。
[CmdletBinding()]
param([switch]$Lan)

function Invoke-Main {
    $script = Join-Path $PSScriptRoot 'Undeployment\【Windows】反部署.ps1\【Windows】反部署.ps1'
    & $script -ResetDatabase -Lan:$Lan
    if (-not $?) { exit 1 }
}

Invoke-Main
