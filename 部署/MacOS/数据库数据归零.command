#!/bin/zsh
# 脚本自述：维修平台数据库数据归零（MacOS）。
# 用 fzf 选择归零方式及备份位置，默认桌面备份；跳过备份须输入全大写 YES。
# 使用登记的部署实例。备份与归零细节见本系统部署说明。

SCRIPT_ENTRY="$0"

main() {
  local script_dir
  script_dir="$(cd -P "$(dirname "$SCRIPT_ENTRY")" && pwd)" || return 1
  exec /bin/zsh "$script_dir/Undeployment/【MacOS】反部署维修工作台.command/【MacOS】反部署维修工作台.command" --reset-database "$@"
}

main "$@"
