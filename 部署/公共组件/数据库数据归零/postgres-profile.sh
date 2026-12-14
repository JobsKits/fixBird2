#!/usr/bin/env bash
# Created by Jobs on 2026年12月10日，星期四.

# MacOS 当前源码的本机调试、同网调试和反部署读取同一份用户私有登记。
# 1 表示未登记，2 表示存在不可信或已损坏的登记。
repair_select_migrated_postgres_profile() {
  [ -z "${WB_RUNTIME_DIR:-}" ] || return 1
  local project_id marker target owner_mode
  project_id="$(printf '%s' "$PROJECT_DIR" | cksum | awk '{print $1}')" || return 2
  marker="$RUNTIME_ROOT.postgres-$project_id.ref"
  [ -e "$marker" ] || [ -L "$marker" ] || return 1
  [ -f "$marker" ] && [ -O "$marker" ] && [ ! -L "$marker" ] || return 2
  owner_mode="$(stat -f '%Lp' "$marker")" || return 2
  [ "$owner_mode" = 600 ] || [ "$owner_mode" = 400 ] || return 2
  target="$RUNTIME_ROOT-PG19-$project_id"
  [ -d "$target" ] && [ -O "$target" ] && [ ! -L "$target" ] || return 2
  [ "$(stat -f '%Lp' "$target")" = 700 ] || return 2
  awk -v project="$PROJECT_DIR" '
    NR == 1 && $0 == "JobsRepairWorkbench-postgres-v1" { version = 1 }
    NR == 2 && $0 == project { repository = 1 }
    END { exit !(NR == 2 && version && repository) }
  ' "$marker" || return 2
  RUNTIME_ROOT="$target"
  MIGRATED_POSTGRES_PROFILE=1
}
