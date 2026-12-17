#!/bin/bash
# 脚本自述：维修平台数据库归零公共组件。
# 用 fzf 选择归零方式及备份位置；跳过备份须输入大写 YES。
# 由本系统归零入口载入，复用配对部署记录和锁。

reset_database_prompt() {
  jobs_prompt_output printf '%s' "$1"
}

reset_database_directory() {
  local entered="$1"
  # 已存在的字面路径优先，其次处理文件管理器拖入的引号和空格转义。
  if [ ! -d "$entered" ]; then
    case "$entered" in
      \"*\") entered="${entered#\"}"; entered="${entered%\"}";;
      \'*\') entered="${entered#\'}"; entered="${entered%\'}";;
      *\\*) entered="$(printf '%s\n' "$entered" | awk '{gsub(/\\([[:space:]\\\047"()&;!$#\[\]{}*?])/,"\034&"); gsub(/\034\\/,""); print}')";;
    esac
  fi
  case "$entered" in '~') entered="$HOME";; '~/'*) entered="$HOME/${entered#\~/}";; esac
  canonical_path "$entered"
}

run_reset_database_fzf() {
  FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$FZF_EXECUTABLE" "$@"
}

choose_reset_database_item() {
  local header="$1" selected result=0 item color='bw'
  shift
  if jobs_prompt_color_ready; then color='header:1:bold,prompt:1:bold'; fi
  selected="$(printf '%s\n' "$@" | run_reset_database_fzf \
    --disabled --no-sort --no-multi --layout=reverse --height=45% --border \
    --delimiter='[|]' --with-nth=2.. --bind=up:up,down:down,esc:abort,ctrl-c:abort \
    --expect=left,shift-left,alt-left,ctrl-left,ctrl-shift-left,alt-shift-left,ctrl-alt-left,ctrl-alt-shift-left --color="$color" --header="$header")" || result=$?
  RESET_DATABASE_CHOICE=''
  case "$result:${selected%%$'\n'*}" in
    0:left|1:left|0:*-left|1:*-left)
      if command -v jobs_config_drain_input >/dev/null 2>&1; then
        jobs_config_drain_input < /dev/tty || { RESET_DATABASE_CHOICE=cancel; return; }
      fi
      RESET_DATABASE_CHOICE=back
      return
      ;;
  esac
  case "$result:$selected" in
    1:*) RESET_DATABASE_CHOICE=empty; return;;
    130:*) RESET_DATABASE_CHOICE=cancel; return;;
    0:$'\n'*) selected="${selected#$'\n'}";;
    *) fail "fzf 无法完成数据库归零选择（退出码 $result）。请检查 fzf 或通过 WB_FZF_BIN 指定可用版本。";;
  esac
  for item in "$@"; do
    if [ "$selected" = "$item" ]; then
      RESET_DATABASE_CHOICE="${selected%%|*}"
      return
    fi
  done
  fail 'fzf 返回了无法识别的数据库归零选项。'
}

choose_reset_database_backup() {
  local entered result desktop="$HOME/Desktop"
  if [ "$EXPECTED_OS" = linux ] && command -v xdg-user-dir >/dev/null 2>&1; then
    local system_desktop
    system_desktop="$(xdg-user-dir DESKTOP 2>/dev/null)" || system_desktop=''
    if [ -n "$system_desktop" ] && [ "$system_desktop" != "$HOME" ]; then desktop="$system_desktop"; fi
  fi
  while :; do
    choose_reset_database_item '备份位置 · ↑/↓ 选择 · 回车确认 · ← 返回上一层 · Esc 取消' \
      "desktop|系统桌面（默认：$desktop）" 'custom|自定义备份目录' 'cancel|取消归零'
    case "$RESET_DATABASE_CHOICE" in
      desktop)
        if [ ! -d "$desktop" ]; then
          printf '%s\n' '系统桌面目录不存在，请另选备份位置。' >&2
          continue
        fi
        entered="$desktop";;
      custom)
        result=0
        jobs_config_read '输入或拖入自定义备份目录（回车返回备份位置）：' || result=$?
        case "$result" in 10) continue ;; 0) entered="$JOBS_CONFIG_ANSWER" ;; *) return 1 ;; esac
        [ -n "$entered" ] || continue;;
      back) return 2;;
      *) return 1;;
    esac
    validate_reset_database_backup "$entered" && return 0
  done
}

validate_reset_database_backup() {
  BACKUP_ROOT="$(reset_database_directory "$1")" || {
    printf '%s\n' '请输入有效的绝对备份目录。' >&2
    return 1
  }
  local protected
  for protected in "$RUNTIME_ROOT" "$PROJECT_ENV_DIR" "$PROJECT_DIR" "$(state_value data_dir)" "$(state_value key_file)"; do
    [ -n "$protected" ] || continue
    case "$BACKUP_ROOT/" in
      "$protected/"*)
        printf '%s\n' '备份目录不能位于运行资料、机器缓存、源码或存储目标内。' >&2
        return 1;;
    esac
  done
  local parent="$BACKUP_ROOT"
  while [ ! -d "$parent" ] && [ ! -e "$parent" ] && [ ! -L "$parent" ]; do parent="$(dirname "$parent")"; done
  if [ ! -d "$parent" ] || [ ! -w "$parent" ] || [ ! -x "$parent" ]; then
    printf '%s\n' '备份位置不可写或不是目录，请另选备份位置。' >&2
    return 1
  fi
}

confirm_reset_database_clear() {
  local result
  while :; do
    result=0
    jobs_config_read '跳过备份将永久清空当前调试业务数据。请输入全大写 YES（区分大小写）：' || result=$?
    case "$result" in 10) return 2 ;; 0) ;; *) return 1 ;; esac
    [ "$JOBS_CONFIG_ANSWER" = YES ] && return 0
    choose_reset_database_item '确认未通过 · ↑/↓ 选择 · 回车确认 · ← 返回上一层 · Esc 取消' \
      'cancel|取消归零（默认）' 'retry|重新输入确认词'
    case "$RESET_DATABASE_CHOICE" in
      retry) continue;;
      back) return 2;;
      *) return 1;;
    esac
  done
}

select_reset_database_action() {
  local result title='归零方式 · ↑/↓ 选择 · 回车确认 · Esc 或 ← 取消'
  if [ "${WB_RESET_ALLOW_BACK:-0}" = 1 ]; then title='归零方式 · ↑/↓ 选择 · 回车确认 · ← 回到上一页配置 · Esc 取消'; fi
  while :; do
    choose_reset_database_item "$title" \
      'backup|备份后归零（默认）' 'clear|不备份直接归零（不可恢复）' 'cancel|取消归零'
    result=0
    case "$RESET_DATABASE_CHOICE" in
      back) if [ "${WB_RESET_ALLOW_BACK:-0}" = 1 ]; then return 10; else return 1; fi ;;
      backup)
        DATA_ACTION=backup
        choose_reset_database_backup || result=$?;;
      clear)
        DATA_ACTION=clear
        confirm_reset_database_clear || result=$?;;
      *) return 1;;
    esac
    case "$result" in
      0) return 0;;
      2) continue;;
      *) return 1;;
    esac
  done
}

assert_database_reset_available() {
  [ ! -e "$DEPLOY_STATE_DIR/undeploy-operation.tsv" ] && [ ! -e "$DEPLOY_STATE_DIR/data-clear-started" ] || fail '此部署正在反部署，请先处理其恢复记录。'
  local binary="$(state_value binary)" expected
  expected="$(awk -F '\t' -v binary="$binary" '$1 == "file" && $2 == binary { print $5 }' "$DEPLOY_STATE_DIR/artifacts.tsv")"
  [ -x "$binary" ] && [ "$(resource_digest "$binary")" = "$expected" ] || fail '部署登记的后端程序缺失或已改变。'
  case "$(state_value storage)" in
    file) [ -z "$(state_value db_dsn)" ] || fail '本地文件实例的存储配置不符。';;
    postgres) recorded_postgres_dsn_digest >/dev/null || exit 1;;
    tidb) [ -n "$(state_value db_dsn)" ] || fail 'TiDB 实例缺少存储配置。';;
    *) fail '无法识别登记的数据库或旧存储类型。';;
  esac
}

database_reset_tool_supports_file() {
  local help_text
  help_text="$("$1" -help 2>&1)" || return 1
  printf '%s\n' "$help_text" | grep -Eq '^[[:space:]]*-reset-file-storage([[:space:]]|$)'
}

database_reset_go_is_usable() {
  local version minor
  [ -x "$1" ] || return 1
  version="$(GOROOT= GOTOOLCHAIN=local GOTELEMETRY=off "$1" version 2>/dev/null)" || return 1
  minor="$(printf '%s\n' "$version" | sed -n 's/^go version go1\.\([0-9][0-9]*\).*/\1/p')"
  [ -n "$minor" ] && [ "$minor" -ge 26 ]
}

find_database_reset_go() {
  if [ -n "${ZSH_VERSION:-}" ]; then setopt LOCAL_OPTIONS NO_NOMATCH; fi
  local platform="$1" candidate
  local -a candidates
  if [ -n "${GO_BIN:-}" ]; then
    case "$GO_BIN" in /*) candidates=("$GO_BIN");; *) candidates=("$PROJECT_DIR/$GO_BIN");; esac
  else
    candidates=("$(command -v go 2>/dev/null || true)"
      "$PROJECT_ENV_DIR"/Tools/Go/go*/"$platform"/go/bin/go
      "$ENV_ROOT"/Go/go*/"$platform"/go/bin/go /usr/local/go/bin/go)
  fi
  for candidate in "${candidates[@]}"; do
    database_reset_go_is_usable "$candidate" || continue
    printf '%s\n' "$candidate"
    return 0
  done
  return 1
}

# 仅解析公网出口地区，不输出或保存 IP。
jobs_download_region() {
  local trace code=0
  JOBS_ROUTE_REGION="${JOBS_DOWNLOAD_REGION:-}"
  if [ -z "$JOBS_ROUTE_REGION" ]; then
    trace="$(curl -q -fsS --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 \
      https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null)" || code=$?
    [ "$code" -lt 128 ] || return "$code"
    if [ "$code" -eq 0 ]; then
      JOBS_ROUTE_REGION="$(printf '%s\n' "$trace" | LC_ALL=C awk '/^loc=/{n++; if ($0 ~ /^loc=[A-Z][A-Z]$/) c=substr($0,5)} END{if (n==1) print c}')"
    fi
  fi
  case "$JOBS_ROUTE_REGION" in
    CN|cn) JOBS_ROUTE_REGION=CN ;;
    XX|T1|'') JOBS_ROUTE_REGION=unknown ;;
    [A-Z][A-Z]|overseas|OVERSEAS) JOBS_ROUTE_REGION=overseas ;;
    *) JOBS_ROUTE_REGION=unknown ;;
  esac
}
jobs_download_route_notice() {
  if [ -n "$2" ] && [ -t 2 ] && [ -z "${NO_COLOR+x}" ] && [ "${TERM:-dumb}" != dumb ] &&
     [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ] &&
     ! env | LC_ALL=C grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null; then
    printf '下载出口 %s · \033[34;4m%s\033[0m\n' "$1" "$2" >&2
  else
    printf '下载出口 %s · %s\n' "$1" "${2:-未取得有效样本，沿用原配置}" >&2
  fi
}
# 只查询公网出口地区。包索引做小流量传输探测，失败不重放安装命令。
jobs_package_source() {
  local official="$1" mirror="$2" probe="$3" region
  local origin rate best=0 code
  JOBS_PACKAGE_SOURCE=''
  command -v curl >/dev/null 2>&1 || return 0
  jobs_download_region || return $?
  region="$JOBS_ROUTE_REGION"
  case "$region" in CN) set -- "$mirror" "$official" ;; *) set -- "$official" ;; esac
  for origin in "$@"; do
    code=0
    rate="$( { curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 2 --max-time 4 \
      --max-filesize 1048576 --speed-limit 32768 --speed-time 3 \
      --write-out '\n%{http_code} %{size_download} %{speed_download} %{time_starttransfer}\n' \
      "$origin/$probe" 2>/dev/null || printf '\nFAILED %s\n' "$?"; } | LC_ALL=C awk '
        /"name"[[:space:]]*:/ || /<a [^>]*href=.*(whl|tar\.gz)/ || /^v[0-9]+\.[0-9]+\.[0-9]+/ {valid=1}
        END{if ($1=="FAILED") exit $2; if (valid && $1==200 && $2>0 && $3>0) print int(($2<16384 && $4<1) ? 65536 : $3)}')" || code=$?
    [ "$code" -lt 128 ] || return "$code"
    [ "$code" -eq 0 ] || continue
    case "$rate" in ''|*[!0-9]*) continue ;; esac
    if [ "$rate" -gt "$best" ]; then best="$rate"; JOBS_PACKAGE_SOURCE="$origin"; fi
    if [ "$rate" -ge 32768 ]; then break; fi
  done
  jobs_download_route_notice "$region" "$JOBS_PACKAGE_SOURCE"
}
# 保留用户 GOENV、私有源、显式空值和离线配置，不改变校验数据库。
jobs_go_source() {
  local config proxy
  [ -z "${GOPROXY+x}" ] || return 0
  config="$(GOTOOLCHAIN=local "$1" env GOENV 2>/dev/null)" || return 0
  if [ "$config" != off ] && [ -f "$config" ]; then
    [ -r "$config" ] && ! grep -q '^GOPROXY=' "$config" || return 0
  fi
  proxy="$(GOTOOLCHAIN=local "$1" env GOPROXY 2>/dev/null)" || return 0
  [ "$proxy" = 'https://proxy.golang.org,direct' ] || return 0
  jobs_package_source https://proxy.golang.org https://goproxy.cn 'golang.org/x/text/@v/list' || return $?
  case "$JOBS_PACKAGE_SOURCE" in
    https://goproxy.cn) export GOPROXY='https://goproxy.cn|https://proxy.golang.org|direct' ;;
    https://proxy.golang.org) export GOPROXY='https://proxy.golang.org|direct' ;;
  esac
}
# 只为有官方 SHA256 锁的 Go / Node 归档切换传输源，校验仍由原流程执行。
jobs_archive_source() {
  local mirror
  JOBS_ARCHIVE_URL="$1" JOBS_ARCHIVE_NEXT='' JOBS_ARCHIVE_SPEED=1024 JOBS_ARCHIVE_SECONDS=45
  command -v curl >/dev/null 2>&1 || return 0
  case "$1" in
    https://go.dev/dl/go[0-9]*.tar.gz) mirror="https://mirrors.aliyun.com/golang/${1##*/}" ;;
    https://nodejs.org/dist/v[0-9]*/node-v*.tar.*) mirror="https://npmmirror.com/mirrors/node/${1#https://nodejs.org/dist/}" ;;
    *) return 0 ;;
  esac
  jobs_download_region || return $?
  if [ "$JOBS_ROUTE_REGION" = CN ]; then
    JOBS_ARCHIVE_URL="$mirror" JOBS_ARCHIVE_NEXT="$1"
  else
    case "$1" in
      https://go.dev/dl/*) JOBS_ARCHIVE_NEXT="https://dl.google.com/go/${1##*/}" ;;
      https://nodejs.org/dist/*) JOBS_ARCHIVE_NEXT="https://nodejs.org/download/release/${1#https://nodejs.org/dist/}" ;;
    esac
  fi
  JOBS_ARCHIVE_SPEED=32768 JOBS_ARCHIVE_SECONDS=20
  jobs_download_route_notice "$JOBS_ROUTE_REGION" "$JOBS_ARCHIVE_URL"
}

jobs_archive_fallback() {
  [ -n "$JOBS_ARCHIVE_NEXT" ] || return 1
  case "$1:${2:-}" in
    5:*|6:*|7:*|16:*|18:*|28:*|33:*|35:*|52:*|55:*|56:*|92:*|22:403|22:404|22:408|22:429|22:5??|22:) ;;
    *) return 1 ;;
  esac
  JOBS_ARCHIVE_URL="$JOBS_ARCHIVE_NEXT" JOBS_ARCHIVE_NEXT='' JOBS_ARCHIVE_SPEED=1024 JOBS_ARCHIVE_SECONDS=45
  printf '下载过慢或不可用，切换到 %s，仍核对官方摘要。\n' "$JOBS_ARCHIVE_URL" >&2
}

# 缺少可用 SDK 时只在本次维护目录引导锁定的官方发行包。
bootstrap_database_reset_go() {
  local arch="$1" row version filename digest url kind archive="$RESET_DATABASE_TOOL_DIR/go.tar.gz"
  row="$(awk -F '\t' -v os="$EXPECTED_OS" -v arch="$arch" '$1=="go" && $2==os && $3==arch {print; exit}' "$PROJECT_DIR/部署/deploy-tools.lock.tsv")" || fail '无法读取 Go 发行包锁定清单。'
  IFS=$'\t' read -r _ _ _ version filename digest url kind <<< "$row"
  printf '%s\n' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' &&
    printf '%s\n' "$digest" | grep -Eq '^[0-9a-f]{64}$' &&
    [ "$kind" = tar.gz ] && [ "$filename" = "go$version.$EXPECTED_OS-$arch.tar.gz" ] &&
    [ "$url" = "https://go.dev/dl/$filename" ] || fail '缺少匹配的官方 Go 锁定包，业务数据保留。'
  message "未找到可用的 Go，正在准备本次归零用的 Go $version。"
  local code
  jobs_archive_source "$url" || return $?
  while :; do
    curl -q --proto '=https' --proto-redir '=https' --location --fail --silent --show-error \
      --speed-limit "$JOBS_ARCHIVE_SPEED" --speed-time "$JOBS_ARCHIVE_SECONDS" --connect-timeout 15 --max-time 300 --output "$archive" "$JOBS_ARCHIVE_URL" && break
    code=$?
    [ "$code" -lt 128 ] || return "$code"
    jobs_archive_fallback "$code" || fail '下载临时 Go 工具失败，业务数据保留。'
  done
  [ "$(hash_file "$archive")" = "$digest" ] || fail '临时 Go 发行包摘要不匹配，业务数据保留。'
  tar -xzf "$archive" -C "$RESET_DATABASE_TOOL_DIR" || fail '临时 Go 发行包无法解包，业务数据保留。'
  database_reset_go_is_usable "$RESET_DATABASE_TOOL_DIR/go/bin/go" || fail '临时 Go 工具健康检查失败，业务数据保留。'
}

# 旧文件实例使用本次编译的维护程序，保留登记程序及其缓存指纹。
build_database_reset_tool() {
  local arch platform go_bin source started="${SECONDS:-0}"
  case "$(uname -m)" in x86_64|amd64) arch=amd64;; arm64|aarch64) arch=arm64;; *) fail '当前架构无法准备兼容的数据库归零工具。';; esac
  case "$EXPECTED_OS" in darwin) platform="MacOS-$arch";; linux) platform="Linux-$arch";; esac
  go_bin="$(find_database_reset_go "$platform")" || go_bin=''
  [ -n "$go_bin" ] || [ -z "${GO_BIN:-}" ] || fail 'GO_BIN 指定的工具不可用或低于 Go 1.26，业务数据保留。'
  source="$PROJECT_DIR/代码/项目代码/后端/后端代码"
  RESET_DATABASE_TOOL_DIR="$(mktemp -d "${TMPDIR:-/tmp}/repair-database-reset.XXXXXXXX")" || fail '无法创建私有归零工具目录。'
  if [ -z "$go_bin" ]; then
    bootstrap_database_reset_go "$arch"
    go_bin="$RESET_DATABASE_TOOL_DIR/go/bin/go"
  fi
  message '正在从当前源码编译临时数据库归零工具。'
  (
    local download_cache="$PROJECT_ENV_DIR/GoCache/$platform/Modules/cache/download" proxy
    cd "$source" && cp go.mod "$RESET_DATABASE_TOOL_DIR/reset.mod" && cp go.sum "$RESET_DATABASE_TOOL_DIR/reset.sum" || exit 1
    export GOROOT= GOTOOLCHAIN=local GOTELEMETRY=off GOWORK=off GOFLAGS= GOOS="$EXPECTED_OS" GOARCH="$arch" CGO_ENABLED=0
    export GOCACHE="$RESET_DATABASE_TOOL_DIR/build" GOMODCACHE="$RESET_DATABASE_TOOL_DIR/modules" GOPATH="$RESET_DATABASE_TOOL_DIR/path" GOTMPDIR="$RESET_DATABASE_TOOL_DIR"
    [ -d "$download_cache" ] || download_cache="$ENV_ROOT/Go/Cache/$platform/Modules/cache/download"
    jobs_go_source "$go_bin" || exit $?
    if [ -d "$download_cache" ]; then
      proxy="$("$go_bin" env GOPROXY)" || exit 1
      download_cache="${download_cache//\%/%25}"
      download_cache="${download_cache// /%20}"
      download_cache="${download_cache//\#/%23}"
      download_cache="${download_cache//\?/%3F}"
      download_cache="${download_cache//,/%2C}"
      download_cache="${download_cache//\|/%7C}"
      export GOPROXY="file://$download_cache|$proxy"
    fi
    "$go_bin" build -mod=readonly -modcacherw -buildvcs=false -modfile="$RESET_DATABASE_TOOL_DIR/reset.mod" \
      -o "$RESET_DATABASE_TOOL_DIR/workbench" ./cmd/workbench
  ) || fail '无法从当前源码构建数据库归零工具，业务数据保留。'
  RESET_DATABASE_BINARY="$RESET_DATABASE_TOOL_DIR/workbench"
  [ -x "$RESET_DATABASE_BINARY" ] && database_reset_tool_supports_file "$RESET_DATABASE_BINARY" || fail '构建产物未通过归零能力检查，业务数据保留。'
  message "临时数据库归零工具已就绪（$((SECONDS - started)) 秒）。" success
}

cleanup_database_reset_tool() {
  [ -n "${RESET_DATABASE_TOOL_DIR:-}" ] || return 0
  if ! rm -r -- "$RESET_DATABASE_TOOL_DIR"; then
    printf '无法移除本次临时归零工具目录：%s\n' "$RESET_DATABASE_TOOL_DIR" >&2
  fi
  RESET_DATABASE_TOOL_DIR=''
  RESET_DATABASE_BINARY=''
}

prepare_database_reset_binary() {
  assert_database_reset_available
  [ -z "${RESET_DATABASE_BINARY:-}" ] || return 0
  RESET_DATABASE_BINARY="$(state_value binary)"
  [ "$(state_value storage)" = file ] || return 0
  local snapshot="$(state_value data_dir)/snapshot.enc"
  if [ ! -e "$snapshot" ] && [ ! -L "$snapshot" ]; then
    RESET_DATABASE_BINARY=''
    return 0
  fi
  database_reset_tool_supports_file "$RESET_DATABASE_BINARY" || build_database_reset_tool
}

prepare_database_reset() {
  if [ -n "${ZSH_VERSION:-}" ]; then setopt LOCAL_OPTIONS NO_NOMATCH; fi
  [ -t 0 ] && [ -t 1 ] || fail '数据库归零需要交互终端。'
  validate_state
  intro_line '1;31' '================ 维修平台数据库数据归零 ================'
  printf '运行目录：%s\n数据目录：%s\n存储模式：%s\n' "$RUNTIME_ROOT" "$(state_value data_dir)" "$(state_value storage)"
  printf '%s\n' '仅清零该实例的业务快照，保留部署和密钥。选定后停止对应服务，完成后重新部署可启动。Esc 或 Ctrl+C 取消。'
  RESET_SETTINGS_HASH="$(hash_file "$DEPLOY_STATE_DIR/settings.tsv")" || fail '无法读取部署配置摘要。'
  [ -z "${WB_RESET_SETTINGS_HASH:-}" ] || [ "$RESET_SETTINGS_HASH" = "$WB_RESET_SETTINGS_HASH" ] || fail '部署原点已变化，保留旧数据。'
  select_fzf
  run_reset_database_fzf --version >/dev/null 2>&1 || fail 'fzf 版本检查失败，请检查 WB_FZF_BIN 或安装可用的 fzf。'
  select_reset_database_action
}

run_database_reset() {
  local result=0
  prepare_database_reset || result=$?
  case "$result" in 10) return 10 ;; 0) ;; *) return 0 ;; esac
  set -o pipefail
  if [ -z "${ZSH_VERSION:-}" ]; then trap release_operation_lock EXIT; fi
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  acquire_undeploy_handoff
  [ "$(hash_file "$DEPLOY_STATE_DIR/settings.tsv")" = "$RESET_SETTINGS_HASH" ] || fail '备份选择期间部署配置已变化，请重试。'
  validate_state
  prepare_database_reset_binary
  stop_recorded_processes
  acquire_operation_lock
  validate_state
  preflight_artifacts
  execute_database_reset
}

# 由独立入口和反部署在同一维护锁下调用。
execute_database_reset() {
  [ "$(hash_file "$DEPLOY_STATE_DIR/settings.tsv")" = "$RESET_SETTINGS_HASH" ] || fail '停机期间部署配置已变化，保留数据。'
  prepare_database_reset_binary

  local data="$(state_value data_dir)" key="$(state_value key_file)" storage="$(state_value storage)"
  if [ "$storage" = file ] && [ ! -e "$data/snapshot.enc" ] && [ ! -L "$data/snapshot.enc" ]; then
    message '当前文件存储没有业务快照，无需归零。'
    return 0
  fi

  local OPERATION_DIR=''
  local -a arguments
  arguments=(-clear-storage -confirm-clear-storage)
  if [ "$storage" = file ]; then arguments=(-reset-file-storage -confirm-clear-storage); fi
  if [ "$DATA_ACTION" = backup ]; then
    umask 077
    mkdir -p "$BACKUP_ROOT" || fail '无法创建备份目录。'
    [ "$(canonical_path "$BACKUP_ROOT")" = "$BACKUP_ROOT" ] || fail '备份目录已改变，保留数据。'
    OPERATION_DIR="$(mktemp -d "$BACKUP_ROOT/repair-database-backup.XXXXXXXX")" || fail '无法建立独立备份目录。'
    message "写入备份：$OPERATION_DIR"
    backup_business_data "$RESET_DATABASE_BINARY"
    local database_backup
    database_backup="$(database_backup_path)" || fail '已验证的备份无法读取，保留数据。'
    arguments+=(-clear-storage-backup "$database_backup")
  fi
  run_recorded_storage "$RESET_DATABASE_BINARY" "${arguments[@]}" >/dev/null 2>&1 || fail '业务快照归零失败，请核对存储状态及已创建的备份。'
  message '当前实例的业务快照已归零。重新部署可启动服务。'
}

offer_database_reset_before_deploy() {
  local entry="$1" answer data key storage=postgres settings_hash
  shift
  local result
  while :; do
    local prompt='部署前是否执行数据库数据归零？直接回车跳过，输入任意字符后回车执行：'
    if command -v jobs_config_read >/dev/null 2>&1; then
      jobs_config_read "$prompt" || return $?
      answer="$JOBS_CONFIG_ANSWER"
    else
      reset_database_prompt "$prompt"
      IFS= read -r answer || return 130
    fi
    [ -n "$answer" ] || return 0
    local DEPLOY_STATE_DIR="$RUNTIME_ROOT/deploy-state"
    if [ ! -e "$DEPLOY_STATE_DIR" ] && [ ! -L "$DEPLOY_STATE_DIR" ]; then
      printf '%s\n' '当前实例尚未登记部署，跳过数据库归零。'
      return 0
    fi
    [ -f "$DEPLOY_STATE_DIR/settings.tsv" ] && [ ! -L "$DEPLOY_STATE_DIR/settings.tsv" ] || fail '部署原点不完整，保留旧数据。'
    settings_hash="$(hash_file "$DEPLOY_STATE_DIR/settings.tsv")" || fail '无法读取部署配置摘要。'
    data="$(deploy_state_path "${WB_DATA_DIR:-$RUNTIME_ROOT/data}")" || fail '数据目录无效。'
    key="$(deploy_state_path "${WB_KEY_FILE:-$(dirname "$data")/keys/storage.key}")" || fail '密钥路径无效。'
    [ "$(deploy_state_value data_dir)" = "$data" ] && [ "$(deploy_state_value key_file)" = "$key" ] &&
      [ "$(deploy_state_value storage)" = "$storage" ] && [ "$(deploy_state_value db_dsn)" = "${WB_POSTGRES_DSN_FILE:-}" ] ||
      fail '已登记存储和本次部署配置不同，保留旧数据。'
    result=0
    WB_RESET_ALLOW_BACK=1 WB_RESET_SETTINGS_HASH="$settings_hash" WB_FZF_BIN="${FZF_EXECUTABLE:-${WB_FZF_BIN:-}}" "$entry" "$@" || result=$?
    [ "$result" = 10 ] || return "$result"
  done
}

choose_database_reset_before_undeploy() {
  local answer result
  RESET_BEFORE_UNDEPLOY=0
  DATA_ACTION=retain
  while :; do
    local prompt='反部署前是否执行数据库数据归零？直接回车执行，输入任意字符后回车跳过：'
    if command -v jobs_config_read >/dev/null 2>&1; then
      jobs_config_read "$prompt" || return $?
      answer="$JOBS_CONFIG_ANSWER"
    else
      reset_database_prompt "$prompt"
      IFS= read -r answer || return 130
    fi
    [ -z "$answer" ] || return 0
    result=0
    WB_RESET_ALLOW_BACK=1 prepare_database_reset || result=$?
    case "$result" in 10) continue ;; 0) ;; *) return 130 ;; esac
    RESET_BEFORE_UNDEPLOY=1
    return 0
  done
}

initialize_database_reset_tool() {
  RESET_DATABASE_TOOL_DIR=''
  RESET_DATABASE_BINARY=''
}

initialize_database_reset_tool
