#!/bin/zsh
# 脚本自述：
# - 核心用途：按部署原点清单反向停止本项目进程、恢复原程序并撤回本次新增依赖。
# - 数据处理：回车进入归零，输入任意字符后回车跳过；归零默认先备份，失败时停止后续操作。
# - 影响范围：仅已登记的本项目资源；保留原有共享工具、其它项目和数据库结构。
# - 运行提示：先阅读并回车，再用fzf明确确认；--check/--plan严格只读，不下载工具。
# >>> Jobs terminal style protection v1 >>>
# 临时保护当前终端配色，业务进程自行管理原有退出清理。
jobs_terminal_style_run() {
    # 无法可靠保存原色时，沿用脚本已有的纯文本约定。
    jobs_terminal_style_plain() {
        PLAIN_OUTPUT=1
        NO_COLOR=1
        FORCE_COLOR=0
        CLICOLOR=0
        ANSI_COLORS_DISABLED=1
        npm_config_color=false
        export PLAIN_OUTPUT NO_COLOR FORCE_COLOR CLICOLOR ANSI_COLORS_DISABLED npm_config_color
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    }
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    fi
    if [ -n "${TMUX:-}${STY:-}" ]; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_tty=$(tty 2>/dev/null) || jobs_terminal_style_plain "$@"
    if ! ps -o pgid= -o tpgid= -p "$$" 2>/dev/null |
         LC_ALL=C awk 'NF == 2 && $1 == $2 && $1 > 0 { foreground = 1 } END { exit !foreground }'; then
        jobs_terminal_style_plain "$@"
    fi
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$jobs_style_tty" ] &&
               kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null; then
                if "$@"; then
                    jobs_style_exit_status=0
                else
                    jobs_style_exit_status=$?
                fi
                exit "$jobs_style_exit_status"
            fi
            ;;
    esac
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_terminal_style_plain "$@"
    jobs_style_saved=''
    jobs_style_saved_rows=''
    jobs_style_applied_rows=''
    jobs_style_changed=0
    jobs_style_applied_complete=0
    jobs_style_query_active=0
    jobs_style_recovery=''
    jobs_style_exit_status=0
    jobs_style_esc=$(printf '\033')
    jobs_style_bel=$(printf '\007')
    # 只接受本次请求对应的 RGB 响应；非协议输入使本次探测失败。
    jobs_terminal_style_query() {
        jobs_style_query_key=$1
        printf '\033]%s;?\007' "$jobs_style_query_key" > /dev/tty || return 1
        jobs_style_reply=''
        for jobs_style_attempt in 1 2 3; do
            jobs_style_piece=$(dd bs=256 count=1 2>/dev/null < /dev/tty)
            jobs_style_reply=$jobs_style_reply$jobs_style_piece
            case $jobs_style_reply in
                *"$jobs_style_bel"|*"$jobs_style_esc\\") break ;;
                '') ;;
                "$jobs_style_esc"*) ;;
                *) break ;;
            esac
        done
        case $jobs_style_reply in
            "$jobs_style_esc]$jobs_style_query_key;rgb:"*"$jobs_style_bel")
                jobs_style_rgb=${jobs_style_reply#"$jobs_style_esc]$jobs_style_query_key;rgb:"}
                jobs_style_rgb=${jobs_style_rgb%"$jobs_style_bel"}
                ;;
            "$jobs_style_esc]$jobs_style_query_key;rgb:"*"$jobs_style_esc\\")
                jobs_style_rgb=${jobs_style_reply#"$jobs_style_esc]$jobs_style_query_key;rgb:"}
                jobs_style_rgb=${jobs_style_rgb%"$jobs_style_esc\\"}
                ;;
            *) return 1 ;;
        esac
        jobs_style_normalized=$(printf '%s\n' "$jobs_style_rgb" | LC_ALL=C awk -F/ '
            NF != 3 { exit 1 }
            {
                for (i = 1; i <= 3; i++) {
                    h = tolower($i)
                    if (length(h) < 1 || length(h) > 4 || h ~ /[^0-9a-f]/) exit 1
                    n = 0
                    for (j = 1; j <= length(h); j++) n = n * 16 + index("0123456789abcdef", substr(h, j, 1)) - 1
                    value[i] = int(n * 65535 / (16 ^ length(h) - 1) + 0.5)
                }
                printf "%d/%d/%d", value[1], value[2], value[3]
            }
        ') || return 1
        [ -n "$jobs_style_normalized" ]
    }
    # 查询可用不代表终端允许改色，按目标值核对实际生效结果。
    jobs_terminal_style_accepts_target() {
        jobs_style_requested_hex=''
        case $1 in
            10|12) jobs_style_requested_hex=ffffff ;;
            11) jobs_style_requested_hex=000000 ;;
            '4;'*)
                jobs_style_requested_index=0
                for jobs_style_requested_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
                    if [ "4;$jobs_style_requested_index" = "$1" ]; then
                        jobs_style_requested_hex=$jobs_style_requested_color
                        break
                    fi
                    jobs_style_requested_index=$((jobs_style_requested_index + 1))
                done
                ;;
        esac
        [ -n "$jobs_style_requested_hex" ] || return 1
        printf '%s|%s\n' "$jobs_style_normalized" "$jobs_style_requested_hex" | LC_ALL=C awk -F'|' '
            function hexbyte(h) {
                return (index("0123456789abcdef", substr(h, 1, 1)) - 1) * 16 + index("0123456789abcdef", substr(h, 2, 1)) - 1
            }
            {
                if (split($1, actual, "/") != 3 || length($2) != 6) exit 1
                for (i = 1; i <= 3; i++) {
                    difference = actual[i] - hexbyte(substr($2, i * 2 - 1, 2)) * 257
                    if (difference < -255 || difference > 255) exit 1
                }
            }
        '
    }
    # 检测到后续改色时只恢复仍由本次保护持有的项，保留独立恢复入口。
    jobs_terminal_style_cleanup() {
        jobs_style_result=$1
        trap '' HUP INT TERM
        if [ "$jobs_style_query_active" = 1 ]; then
            stty "$jobs_style_stty" 2>/dev/null < /dev/tty || :
            jobs_style_query_active=0
        fi
        if [ "$jobs_style_changed" = 1 ]; then
            jobs_style_cleanup_ok=0
            jobs_style_conflicts=''
            jobs_style_restore_safe=''
            if [ "$jobs_style_applied_complete" = 1 ]; then
                jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''
                if [ -n "$jobs_style_stty" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
                    jobs_style_query_active=1
                    jobs_style_cleanup_ok=1
                    while IFS='|' read -r jobs_style_key jobs_style_expected jobs_style_original; do
                        [ -n "$jobs_style_key" ] || continue
                        if ! jobs_terminal_style_query "$jobs_style_key"; then
                            jobs_style_cleanup_ok=0
                            break
                        fi
                        if [ "$jobs_style_normalized" = "$jobs_style_expected" ]; then
                            jobs_style_restore_safe=$jobs_style_restore_safe$jobs_style_original
                        else
                            jobs_style_conflicts="$jobs_style_conflicts $jobs_style_key"
                        fi
                    done <<JOBS_STYLE_APPLIED
$jobs_style_applied_rows
JOBS_STYLE_APPLIED
                    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || jobs_style_cleanup_ok=0
                    jobs_style_query_active=0
                fi
            fi
            if [ "$jobs_style_cleanup_ok" = 1 ] && printf '%s\033[0m' "$jobs_style_restore_safe" > /dev/tty; then
                if [ -z "$jobs_style_conflicts" ]; then
                    rm -f "$jobs_style_recovery"
                    rmdir "${jobs_style_recovery%/*}" 2>/dev/null || :
                else
                    printf '检测到运行期间的配色变更，已保留这些项：%s\n' "$jobs_style_conflicts" >&2
                    printf '确认要覆盖后续改色时才使用恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
                    [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
                fi
            else
                printf '终端配色未能安全自动恢复；确认覆盖当前配色后可运行：sh "%s"\n' "$jobs_style_recovery" >&2
                [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
            fi
        fi
        if [ "${2:-}" = continue ]; then
            jobs_style_cleanup_status=$jobs_style_result
            return 0
        fi
        exit "$jobs_style_result"
    }
    trap 'jobs_terminal_style_cleanup "$jobs_style_exit_status"' 0
    trap 'jobs_style_exit_status=129; exit 129' HUP
    trap 'jobs_style_exit_status=130; exit 130' INT
    trap 'jobs_style_exit_status=143; exit 143' TERM
    if ! stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    for jobs_style_key in 10 11 12 '4;0' '4;1' '4;2' '4;3' '4;4' '4;5' '4;6' '4;7' '4;8' '4;9' '4;10' '4;11' '4;12' '4;13' '4;14' '4;15'; do
        if ! jobs_terminal_style_query "$jobs_style_key"; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_saved=$jobs_style_saved$jobs_style_reply
        jobs_style_saved_rows="$jobs_style_saved_rows$jobs_style_key|$jobs_style_reply
"
    done
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '%s\n' '终端不支持完整配色保存，或启动时收到其它输入；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_recovery_dir=$(umask 077; mktemp -d "${TMPDIR:-/tmp}/jobs-terminal-style.XXXXXX") || jobs_terminal_style_plain "$@"
    jobs_style_recovery=$jobs_style_recovery_dir/restore.sh
    if ! (umask 077; {
        printf '#!/bin/sh\n'
        printf '[ -t 0 ] && [ "$(tty)" = '\''%s'\'' ] || { printf '\''请在原终端运行恢复入口。\\n'\'' >&2; exit 1; }\n' "$jobs_style_tty"
        printf 'printf '\''本操作会覆盖此终端当前配色。确认恢复脚本启动前的配色，请输入全大写 YES（区分大小写）：'\'' >&2\n'
        printf 'IFS= read -r jobs_restore_choice\n[ "$jobs_restore_choice" = YES ] || exit 1\n'
        printf 'printf '\''%%s\\033[0m'\'' '\''%s'\'' > /dev/tty\n' "$jobs_style_saved"
    } > "$jobs_style_recovery"); then
        printf '%s\n' '无法保存终端配色恢复入口；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    printf '正在准备本次终端临时配色；强退后恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
    jobs_style_changed=1
    printf '\033]10;#ffffff\007\033]11;#000000\007\033]12;#ffffff\007' > /dev/tty
    jobs_style_index=0
    for jobs_style_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
        printf '\033]4;%s;#%s\007' "$jobs_style_index" "$jobs_style_color" > /dev/tty
        jobs_style_index=$((jobs_style_index + 1))
    done
    printf '\033[0m' > /dev/tty
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || { jobs_style_exit_status=1; exit 1; }
    stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    jobs_style_targets_ok=1
    while IFS='|' read -r jobs_style_key jobs_style_original; do
        [ -n "$jobs_style_key" ] || continue
        if ! jobs_terminal_style_query "$jobs_style_key"; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_applied_rows="$jobs_style_applied_rows$jobs_style_key|$jobs_style_normalized|$jobs_style_original
"
        if ! jobs_terminal_style_accepts_target "$jobs_style_key"; then
            jobs_style_targets_ok=0
        fi
    done <<JOBS_STYLE_ORIGINAL
$jobs_style_saved_rows
JOBS_STYLE_ORIGINAL
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '%s\n' '无法核实本次临时配色，已停止启动业务。' >&2
        jobs_style_exit_status=1
        exit 1
    fi
    jobs_style_applied_complete=1
    if [ "$jobs_style_targets_ok" != 1 ]; then
        jobs_terminal_style_cleanup 0 continue
        jobs_style_changed=0
        if [ "$jobs_style_cleanup_status" != 0 ]; then
            jobs_style_exit_status=1
            exit 1
        fi
        trap 'jobs_style_exit_status=129; exit 129' HUP
        trap 'jobs_style_exit_status=130; exit 130' INT
        trap 'jobs_style_exit_status=143; exit 143' TERM
        printf '%s\n' '终端未接受本次配色，已恢复原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    printf '%s\n' '本次终端已临时使用黑底白字。' >&2
    JOBS_TERMINAL_STYLE_TTY=$jobs_style_tty
    JOBS_TERMINAL_STYLE_OWNER=$$
    export JOBS_TERMINAL_STYLE_TTY JOBS_TERMINAL_STYLE_OWNER
    if "$@"; then
        jobs_style_exit_status=0
    else
        jobs_style_exit_status=$?
    fi
    exit "$jobs_style_exit_status"
}
# 仅监督直接执行的入口；被 source 时不切换配色、不重新执行业务。
jobs_terminal_style_bootstrap() {
    jobs_style_bootstrap_script=$1
    shift
    if [ -n "${ZSH_VERSION:-}" ]; then
        case ${ZSH_EVAL_CONTEXT:-} in
            *:file|*:file:*) return 0 ;;
        esac
    elif [ -n "${BASH_VERSION:-}" ] && [ "${BASH_SOURCE:-$jobs_style_bootstrap_script}" != "$jobs_style_bootstrap_script" ]; then
        return 0
    fi
    if [ "${JOBS_TERMINAL_STYLE_REEXEC:-}" = "$jobs_style_bootstrap_script" ]; then
        unset JOBS_TERMINAL_STYLE_REEXEC
        return 0
    fi
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       [ -n "${TMUX:-}${STY:-}" ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        return 0
    fi
    # Apple 终端支持 ANSI 文字颜色，跳过可能失答并吞掉按键的调色板查询。
    [ "${TERM_PROGRAM:-}" = Apple_Terminal ] && return 0
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null &&
               [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$(tty 2>/dev/null)" ]; then
                return 0
            fi
            ;;
    esac
    JOBS_TERMINAL_STYLE_REEXEC=$jobs_style_bootstrap_script
    export JOBS_TERMINAL_STYLE_REEXEC
    jobs_terminal_style_run /bin/zsh "$jobs_style_bootstrap_script" "$@"
    jobs_style_bootstrap_result=$?
    exit "$jobs_style_bootstrap_result"
}
jobs_terminal_style_bootstrap "$0" "$@"
# <<< Jobs terminal style protection v1 <<<

# JOBS_INPUT_CHOICE_STYLE_BEGIN
# 只负责显示，不读取答案或改变业务模式。
jobs_prompt_color_ready() {
  [ -z "${NO_COLOR+x}" ] && [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] &&
    [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ] &&
    ! env | LC_ALL=C grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null
}
# 仅显式等待输入的提示加粗；普通终端消息保留原有颜色。
jobs_prompt_format() {
  /usr/bin/awk -v mode="${1:-plain}" -v frame="${2:-0}" '
    function render(text) {
      if (mode == "original") return text
      gsub(esc "\\[[0-9;:]*m", "", text)
      if (mode == "prompt" && length(text)) return esc "[1;31m" text esc "[0m"
      return text
    }
    BEGIN { esc = sprintf("%c", 27); first = 1 }
    {
      if (frame == 1) {
        if (!first) printf "%s\n", render(pending)
        pending = $0
      } else {
        if (!first) printf "\n"
        printf "%s", render($0)
      }
      first = 0
    }
    END {
      if (frame == 1 && !first) {
        sub(sprintf("%c", 1) "$", "", pending)
        printf "%s", render(pending)
      }
    }
  '
}
# read 的提示输出到 stderr；命令替换内 stdout 是管道。
jobs_prompt_render() {
  local mode=plain
  if [ -t 0 ] && [ -t 2 ] && jobs_prompt_color_ready; then mode=prompt; fi
  printf '%s' "$1" | jobs_prompt_format "$mode"
}
# 保留原末尾换行，过滤器只消费本轮追加的最后一个结束标记。
jobs_prompt_filter() {
  local mode=plain
  if [ -t 1 ] && jobs_prompt_color_ready; then mode="${1:-prompt}"; fi
  { /bin/cat; printf '\001'; } | jobs_prompt_format "$mode" 1
}
# 仅包装原 printf/echo/print 展示，原参数、尾换行与显示命令退出码保持不变。
jobs_prompt_output() {
  local jobs_prompt_status=0 jobs_prompt_stderr=0 jobs_prompt_arg="" jobs_prompt_previous=""
  local jobs_prompt_mode=plain
  if [ -t 0 ]; then jobs_prompt_mode=prompt; fi
  if [ "${1:-}" = print ]; then
    for jobs_prompt_arg in "$@"; do
      case "$jobs_prompt_arg" in -?*u2*|-u2) jobs_prompt_stderr=1 ;; esac
      if [ "$jobs_prompt_previous" = -u ] && [ "$jobs_prompt_arg" = 2 ]; then jobs_prompt_stderr=1; fi
      jobs_prompt_previous="$jobs_prompt_arg"
      [ "$jobs_prompt_arg" != -- ] || break
    done
  fi
  if [ -n "${ZSH_VERSION:-}" ]; then
    if [ "$jobs_prompt_stderr" = 1 ]; then
      "$@" 2>&1 | jobs_prompt_filter "$jobs_prompt_mode" >&2
      jobs_prompt_status=$(( ${pipestatus[1]} != 0 ? ${pipestatus[1]} : ${pipestatus[2]} ))
    else
      "$@" | jobs_prompt_filter "$jobs_prompt_mode"
      jobs_prompt_status=$(( ${pipestatus[1]} != 0 ? ${pipestatus[1]} : ${pipestatus[2]} ))
    fi
  elif [ -n "${BASH_VERSION:-}" ]; then
    "$@" | jobs_prompt_filter "$jobs_prompt_mode"
    jobs_prompt_status=$(( ${PIPESTATUS[0]} != 0 ? ${PIPESTATUS[0]} : ${PIPESTATUS[1]} ))
  else
    "$@" | jobs_prompt_filter "$jobs_prompt_mode"
    jobs_prompt_status=$?
  fi
  return "$jobs_prompt_status"
}
# 同步保留纯文本日志与终端普通消息颜色。
jobs_prompt_tee() {
  local jobs_prompt_log="$1" jobs_prompt_line="" jobs_prompt_newline=0
  while :; do
    jobs_prompt_line=""
    if IFS= read -r jobs_prompt_line; then jobs_prompt_newline=1; else jobs_prompt_newline=0; [ -n "$jobs_prompt_line" ] || break; fi
    if [ "$jobs_prompt_newline" = 1 ]; then
      { printf '%s\n' "$jobs_prompt_line"; printf '\001'; } | jobs_prompt_format plain 1 >> "$jobs_prompt_log" || return $?
      printf '%s\n' "$jobs_prompt_line" | jobs_prompt_filter original || return $?
    else
      { printf '%s' "$jobs_prompt_line"; printf '\001'; } | jobs_prompt_format plain 1 >> "$jobs_prompt_log" || return $?
      printf '%s' "$jobs_prompt_line" | jobs_prompt_filter original || return $?
    fi
  done
}
# JOBS_INPUT_CHOICE_STYLE_END

SCRIPT_ENTRY="$0"
PROJECT_DIR=""
RUNTIME_ROOT=""
MIGRATED_POSTGRES_PROFILE=0
ENV_ROOT=""
DEPLOY_STATE_DIR=""
DEPLOY_OPERATION_LOCK=""
DEPLOY_LOCK_HELD=0
UNDEPLOY_HANDOFF_FD=""
PROJECT_ENV_DIR=""
FZF_EXECUTABLE=""
DATA_ACTION=""
BACKUP_ROOT=""
OPERATION_DIR=""
CHECK_MODE=0
PLAN_MODE=0
LAN_MODE=0
OUTPUT_COLOR=0
EXPECTED_OS="darwin"
EXPECTED_DISTRO=""

# 只解析绝对路径和现有祖先，不依赖启动目录或执行状态文件。
# 读取私有清单中的单个字段，不执行状态内容。
state_value() {
  awk -F '\t' -v key="$1" '$1==key{sub(/^[^\t]*\t/,"");print;exit}' "$DEPLOY_STATE_DIR/settings.tsv"
}
# 规范化绝对路径并拒绝控制字符与未解析的穿越片段。
canonical_path() {
  local value="$1" suffix='' parent
  case "$value" in */../*|*/./*|*/..|*/.) return 1;; ''|*$'\n'*|*$'\t'*|*$'\r'*) return 1;; /*) ;; *) return 1;; esac
  while [ ! -d "$value" ]; do
    parent="$(dirname "$value")"; [ "$parent" != "$value" ] || return 1
    suffix="/$(basename "$value")$suffix"; value="$parent"
  done
  printf '%s%s\n' "$(cd -P "$value" && pwd)" "$suffix"
}
# 使用已有SHA256基础工具计算单文件摘要。
hash_file() {
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{print $1}';
  elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}';
  else return 1; fi
}
# 指纹含相对文件名与目录，拒绝任何软链接，避免误删指向其它资源的目录。
resource_digest() {
  local target="$1"
  [ ! -L "$target" ] || return 1
  if [ -f "$target" ]; then hash_file "$target"; return; fi
  [ -d "$target" ] || { printf '%s\n' absent; return; }
  [ -z "$(find "$target" -type l -print -quit)" ] || return 1
  (cd "$target" && { if command -v shasum >/dev/null 2>&1; then find . -type f -exec shasum -a 256 {} +; else find . -type f -exec sha256sum {} +; fi; find . -type d -print; } | LC_ALL=C sort | { if command -v shasum >/dev/null 2>&1; then shasum -a 256; else sha256sum; fi; } | awk '{print $1}')
}
# 终端和已建立的操作日志同步输出纯文本。
message() {
  if [ "${2:-}" = success ] && [ -t 1 ] && jobs_prompt_color_ready; then
    printf '\033[1;32m%s\033[0m\n' "$1"
  else
    printf '%s\n' "$1"
  fi
  [ -z "$OPERATION_DIR" ] || printf '%s\n' "$1" >> "$OPERATION_DIR/operation.log"
}
# 明确报错并保留当前恢复依据。
fail() { message "✖ $1" >&2; exit 1; }
# 固定自述按终端能力显示颜色，非交互与NO_COLOR保持纯文本。
intro_line() {
  if [ -t 1 ] && [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] && [ -z "${NO_COLOR+x}" ]; then
    printf '\033[%sm%s\033[0m\n' "$1" "$2"
  else
    printf '%s\n' "$2"
  fi
}
# 运行时说明为脚本内固定文本，普通调用先确认，计划入口不落盘。
show_script_intro_and_wait() {
  parse_options "$@"
  if [ -n "${ZSH_VERSION:-}" ]; then setopt NO_NOMATCH; fi
  intro_line '1;32' '================ 维修平台配对反部署 ================'
  intro_line '0;32' '恢复部署原点：停止清单中身份匹配的进程，撤回本项目新增SDK／依赖并恢复原程序。'
  intro_line '0;32' '确认恢复范围后，可进入归零菜单（默认备份）或跳过并保留业务数据和密钥。'
  intro_line '0;32' '不会删除其它项目、共享已有SDK、数据库结构或自行配置的DNS／订阅。'
  intro_line '0;32' '常规原点由双击入口定位。独立同网联调和已登记的仅本机 PostgreSQL 调试原点用 --lan 选择。'
  intro_line '0;32' 'Esc／空选取消。--check／--plan 只读，不安装或下载 fzf。'
  if [ "$CHECK_MODE" = 1 ] || [ "$PLAN_MODE" = 1 ]; then return; fi
  [ -t 0 ] && [ -t 1 ] || fail '正常反部署需要交互终端；只读审阅使用--check或--plan。'
  local intro_input
  while true; do
    jobs_prompt_render '按回车继续，Ctrl+C 取消。' >&2
    IFS= read -r intro_input || exit 130
    [[ -z "$intro_input" ]] && break
  done
}
prepare_context() {
  local dir target parent guard=0 current="$SCRIPT_ENTRY"
  case "$current" in /*) ;; *) current="$(pwd)/$current";; esac
  while [ -L "$current" ]; do
    [ "$guard" -lt 16 ] || fail '入口软链接层数异常。'
    parent="$(cd -P "$(dirname "$current")" && pwd)" || exit 1
    target="$(readlink "$current")" || exit 1
    case "$target" in /*) current="$target";; *) current="$parent/$target";; esac
    guard=$((guard + 1))
  done
  dir="$(cd -P "$(dirname "$current")" && pwd)" || exit 1
  while [ "$dir" != / ]; do
    if [ -f "$dir/项目代码/服务端代码/后端代码/go.mod" ]; then PROJECT_DIR="$dir"; break; fi
    dir="$(dirname "$dir")"
  done
  [ -n "$PROJECT_DIR" ] || fail '找不到完整维修项目。'
  case "$(uname -s)" in
    Darwin) [ "$EXPECTED_OS" = darwin ] || fail '请使用MacOS对应入口。'; ENV_ROOT="${WB_ENV_ROOT:-$HOME/Library/Caches/JobsSoftwareEnvironments}"; RUNTIME_ROOT="${WB_RUNTIME_DIR:-$HOME/Library/Application Support/JobsSoftwareProjects/RepairWorkbench/Runtime}";;
    Linux) [ "$EXPECTED_OS" = linux ] || fail '请使用Linux对应入口。'; ENV_ROOT="${WB_ENV_ROOT:-${XDG_CACHE_HOME:-$HOME/.cache}/JobsSoftwareEnvironments}"; RUNTIME_ROOT="${WB_RUNTIME_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/JobsSoftwareProjects/RepairWorkbench/Runtime}";
      [ "$(awk -F= '$1=="ID"{gsub(/"/,"",$2);print;exit}' /etc/os-release)" = "$EXPECTED_DISTRO" ] || fail '发行版不匹配，请使用本系统入口。';;
    *) fail '此入口仅支持对应MacOS／Linux。';;
  esac
  if [ "$EXPECTED_OS" = darwin ] && [ "$LAN_MODE" = 1 ]; then
    local profile_status=0
    repair_select_migrated_postgres_profile || profile_status=$?
    [ "$profile_status" -lt 2 ] || fail '迁移的 PostgreSQL 本机资料登记异常，请核对登记文件。'
  fi
  if [ "$MIGRATED_POSTGRES_PROFILE" != 1 ] && [ "$LAN_MODE" = 1 ] && [ -z "${WB_RUNTIME_DIR:-}" ]; then
    local project_id
    project_id="$(printf '%s' "$PROJECT_DIR" | cksum | awk '{print $1}')"
    RUNTIME_ROOT="$RUNTIME_ROOT-LAN-$project_id"
  fi
  RUNTIME_ROOT="$(canonical_path "$RUNTIME_ROOT")" || fail '运行资料路径无效。'
  ENV_ROOT="$(canonical_path "$ENV_ROOT")" || fail '机器环境路径无效。'
  DEPLOY_STATE_DIR="$RUNTIME_ROOT/deploy-state"
  DEPLOY_OPERATION_LOCK="$RUNTIME_ROOT/.deployment-operation.lock"
}
# 只允许原清单中的固定程序、本项目专属环境和原子创建的会话目录。
validate_state() {
  [ -d "$DEPLOY_STATE_DIR" ] && [ ! -L "$DEPLOY_STATE_DIR" ] || fail '没有有效部署原点清单；保留旧环境，不能推测原有SDK归属。'
  local file project_id runtime_id target kind before backup signature n protected
  for file in settings.tsv artifacts.tsv processes.tsv; do
    [ -f "$DEPLOY_STATE_DIR/$file" ] && [ ! -L "$DEPLOY_STATE_DIR/$file" ] && [ -O "$DEPLOY_STATE_DIR/$file" ] || fail '部署清单缺失、归属异常或是软链接。'
  done
  [ "$(state_value schema)" = 1 ] && [ "$(state_value project_root)" = "$PROJECT_DIR" ] && [ "$(state_value runtime_root)" = "$RUNTIME_ROOT" ] && [ "$(state_value env_root)" = "$ENV_ROOT" ] || fail '部署清单与当前项目或目录不匹配。'
  project_id="$(printf '%s' "$PROJECT_DIR" | cksum | awk '{print $1}')"
  if [ "$MIGRATED_POSTGRES_PROFILE" = 1 ]; then
    project_id="$project_id-pg19"
  elif [ "$LAN_MODE" = 1 ]; then
    project_id="$project_id-lan"
    if [ -n "${WB_RUNTIME_DIR:-}" ]; then
      runtime_id="$(printf '%s' "$RUNTIME_ROOT" | cksum | awk '{print $1}')"
      project_id="$project_id-$runtime_id"
    fi
  fi
  PROJECT_ENV_DIR="$ENV_ROOT/Projects/RepairWorkbench/$project_id"
  [ "$(state_value project_env)" = "$PROJECT_ENV_DIR" ] && [ "$(state_value binary)" = "$RUNTIME_ROOT/workbench" ] || fail '部署清单资源超出本项目作用域。'
  for target in "$(state_value data_dir)" "$(state_value key_file)"; do
    [ -n "$target" ] && [ "$target" = "$(canonical_path "$target")" ] && [ ! -L "$target" ] || fail '数据或密钥目标不是规范绝对路径。'
    case "$target" in "$PROJECT_DIR/"*) fail '数据或密钥不能位于源码目录。';; esac
    case "$PROJECT_DIR/|$ENV_ROOT/|$RUNTIME_ROOT/|$HOME/" in *"$target/"*) fail '数据或密钥目标覆盖关键根目录，拒绝删除。';; esac
  done
  while IFS=$'\t' read -r kind target before backup signature; do
    [ "$target" = "$(canonical_path "$target")" ] && [ ! -L "$target" ] || fail '清单含软链接或非规范目标。'
    case "$kind:$target" in
      "file:$RUNTIME_ROOT/workbench"|"tree:$PROJECT_ENV_DIR"|"tree:$RUNTIME_ROOT/local-https-ca") ;;
      "session:$RUNTIME_ROOT"/deploy-session.*) [ "$(dirname "$target")" = "$RUNTIME_ROOT" ] || fail '会话目录越界。';;
      *) fail '清单含未知资源，停止而不扩大清理范围。';;
    esac
    for protected in "$(state_value data_dir)" "$(state_value key_file)"; do
      case "$protected/" in "$target/"*) fail '恢复产物与业务资料路径重叠。';; esac
      case "$target/" in "$protected/"*) fail '恢复产物与业务资料路径重叠。';; esac
    done
    case "$before" in absent) [ "$backup" = '-' ] || fail '原点记录异常。';; existing)
      n="${backup#previous/}"; case "$n" in ''|*[!0-9]*) fail '原件备份路径越界。';; esac
      [ "$backup" = "previous/$n" ] && [ -e "$DEPLOY_STATE_DIR/$backup" ] && [ ! -L "$DEPLOY_STATE_DIR/$backup" ] || fail '原件备份不可用。';;
      *) fail '原点类别无效。';;
    esac
    if [ "$before" = existing ]; then
      [ -f "$DEPLOY_STATE_DIR/$backup.sha256" ] && [ "$(resource_digest "$DEPLOY_STATE_DIR/$backup")" = "$(cat "$DEPLOY_STATE_DIR/$backup.sha256")" ] || fail '原件恢复副本校验失败。'
    fi
  done < "$DEPLOY_STATE_DIR/artifacts.tsv"
}
# 仅复用已有选择器，反部署不引入新的安装。
select_fzf() {
  local candidate="${WB_FZF_BIN:-$(command -v fzf 2>/dev/null || true)}"
  if [ -n "$candidate" ] && [ -x "$candidate" ]; then FZF_EXECUTABLE="$candidate"; return; fi
  for candidate in "$PROJECT_ENV_DIR"/Tools/Fzf/*/*/fzf "$ENV_ROOT"/Fzf/*/*/fzf; do
    [ -x "$candidate" ] && { FZF_EXECUTABLE="$candidate"; return; }
  done
  fail '没有可用fzf；请指定已有WB_FZF_BIN，本反部署入口不会为删除额外安装依赖。'
}
# 隔离fzf用户配置并把空选、取消与异常作为停止。
# 使用当前终端的行编辑，仅在有上一页时拦截左方向键。
# 退页后等当前按键队列安静，再显示上一页，避免旧回车确认新页面。
jobs_config_drain_input() {
    [[ -t 0 || -t 2 ]] || return 0
    local pending_key='' started=$SECONDS
    while IFS= read -r -s -k 1 -t 0.15 pending_key 2>/dev/null; do
        [[ "$pending_key" != $'\003' && "$pending_key" != $'\004' ]] || return 130
        (( SECONDS - started < 2 )) || return 130
    done
    return 0
}

# 终端的普通、应用光标和带修饰键的左方向键共用返回动作。
jobs_config_bind_left() {
    local keymap="$1" widget="$2" modifier
    bindkey -M "$keymap" $'\e[D' "$widget" &&
        bindkey -M "$keymap" $'\eOD' "$widget" &&
        bindkey -M "$keymap" $'\e\e[D' "$widget" &&
        bindkey -M "$keymap" $'\e\eOD' "$widget" || return 1
    for modifier in {2..8}; do
        bindkey -M "$keymap" $'\e[1;'"$modifier"D "$widget" || return 1
    done
}

jobs_config_back_widget() {
    config_went_back=1
    BUFFER=''
    zle accept-line
}
jobs_config_read() {
    local config_went_back=0 read_status=0 KEYTIMEOUT=30
    JOBS_CONFIG_ANSWER=''
    if [[ ! -t 0 ]]; then
        jobs_prompt_output printf '%s' "$1"
        IFS= read -r JOBS_CONFIG_ANSWER || return 130
        return 0
    fi
    local keymap="jobs-config-$$"
    bindkey -N "$keymap" emacs || return 2
    zle -N jobs-config-back jobs_config_back_widget
    if ! jobs_config_bind_left "$keymap" jobs-config-back; then
        bindkey -D "$keymap"
        zle -D jobs-config-back
        return 2
    fi
    jobs_prompt_output printf '%s' "$1（← 回到上一页配置）"
    vared -e -M "$keymap" -m "$keymap" JOBS_CONFIG_ANSWER || read_status=$?
    bindkey -D "$keymap"
    zle -D jobs-config-back
    if (( config_went_back )); then
        jobs_config_drain_input || return $?
        return 10
    fi
    (( read_status == 0 )) && [[ "$JOBS_CONFIG_ANSWER" != *$'\e'* ]] || return 130
}

choose() {
  local prompt="$1" header="$2" allow_back="${3:-0}" chosen result=0
  local -a keys=(--bind='up:up,down:down,esc:abort,ctrl-c:abort')
  if [ "$allow_back" = 1 ]; then keys+=(--expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-alt-left,ctrl-shift-left,ctrl-alt-shift-left); header="$header；← 回到上一页配置"; fi
  chosen="$(FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$FZF_EXECUTABLE" --no-multi --delimiter='\t' --with-nth=2 --layout=reverse --border "${keys[@]}" --prompt="$prompt" --header="$header")" || result=$?
  local pressed_key="${chosen%%$'\n'*}"
  if [[ "$allow_back" == 1 && ( "$pressed_key" == left || "$pressed_key" == *-left ) ]] && (( result == 0 || result == 1 )); then
    jobs_config_drain_input || return $?
    return 10
  fi
  case "$result" in 0) ;; 1|130) return 130;; *) return "$result";; esac
  chosen="${chosen#$'\n'}"
  [ -n "$chosen" ] || return 130
  printf '%s\n' "${chosen%%$'\t'*}"
}
select_data_action() {
  local result=0
  while :; do
    DATA_ACTION="$(printf 'backup\t数据库／文件数据备份（默认）\nclear\t数据库／文件数据清零（不保留本次业务备份）\ncancel\t取消\n' | choose '数据处理 > ' '备份成功并核验后清理原数据；Esc取消。' 1)" || return $?
    case "$DATA_ACTION" in backup|clear) ;; cancel) return 130;; *) fail '数据选择无效。';; esac
    result=0
    confirm_undeploy_execution || result=$?
    [ "$result" = 10 ] || return "$result"
  done
}
confirm_undeploy_execution() {
  local choice result
  while :; do
    message "作用范围：程序 $(state_value binary)；本项目环境 $PROJECT_ENV_DIR"
    message "业务数据：$(state_value data_dir)；匹配密钥：$(state_value key_file)；存储：$(state_value storage)"
    choice="$(printf 'cancel\t取消（默认）\nexecute\t已核对范围，执行配对反部署\n' | choose '执行确认 > ' '先停止本次进程；备份失败、资源指纹冲突或PID复用会停止后续操作。' 1)" || return $?
    [ "$choice" = execute ] || return 130
    if [ "${DATA_ACTION:-}" != clear ]; then return 0; fi
    result=0
    jobs_config_read '清零不可恢复；按回车确认，其它输入取消：' || result=$?
    case "$result" in
      10) continue ;;
      0) [ -z "$JOBS_CONFIG_ANSWER" ] || return 130; return 0 ;;
      *) return "$result" ;;
    esac
  done
}
# 比较启动时间与完整命令后才停止，PID被复用或权限不明时绝不发送信号。
stop_recorded_processes() {
  local role pid started command current_started current_command count
  while IFS=$'\t' read -r role pid started command; do
    case "$pid" in ''|*[!0-9]*) fail '进程清单PID无效。';; esac
    if ! kill -0 "$pid" 2>/dev/null; then
      [ -z "$(LC_ALL=C ps -p "$pid" -o lstart= 2>/dev/null)" ] || fail '进程权限不明，保留并停止。'
      continue
    fi
    current_started="$(LC_ALL=C ps -p "$pid" -o lstart= | sed 's/^ *//')"
    current_command="$(LC_ALL=C ps -p "$pid" -o command=)"
    [ "$started" = "$current_started" ] && [ "$command" = "$current_command" ] || fail "PID $pid 身份已变化，未发送停止信号。"
    kill -TERM "$pid" || fail '无法停止归属已核验的进程。'
    count=0
    while kill -0 "$pid" 2>/dev/null && [ "$count" -lt 100 ]; do sleep 0.1; count=$((count+1)); done
    kill -0 "$pid" 2>/dev/null && fail '进程未在宽限内退出；保留数据与依赖，不强行清理。'
  done < "$DEPLOY_STATE_DIR/processes.tsv"
}
# 原子取得与部署共用的操作锁，避免并发写入。
acquire_undeploy_handoff() {
  local key lock_file
  [ -z "$UNDEPLOY_HANDOFF_FD" ] || return 0
  zmodload zsh/system || fail '无法加载系统文件锁，未停止部署实例。'
  key="$(printf '%s' "$RUNTIME_ROOT" | shasum -a 256 | awk '{print $1}')"
  lock_file="${TMPDIR:-/tmp}/repair-deploy-handoff-$UID-$key.lock"
  [ ! -L "$lock_file" ] && { [ ! -e "$lock_file" ] || { [ -f "$lock_file" ] && [ -O "$lock_file" ]; }; } || fail '交接锁归属异常。'
  if [ ! -e "$lock_file" ]; then (set -C; : > "$lock_file") 2>/dev/null || { [ -f "$lock_file" ] && [ ! -L "$lock_file" ] && [ -O "$lock_file" ]; } || fail '无法创建交接锁。'; fi
  zsystem flock -t 30 -f UNDEPLOY_HANDOFF_FD "$lock_file" || fail '另一轮部署或反部署正在交接，未停止任何实例。'
}
acquire_operation_lock() {
  acquire_undeploy_handoff
  mkdir "$DEPLOY_OPERATION_LOCK" 2>/dev/null || fail '仍有部署操作或异常残留锁；核对原终端，不能删除锁绕过。'
  DEPLOY_LOCK_HELD=1
  printf '%s\n' "$$" > "$DEPLOY_OPERATION_LOCK/owner"
  printf 'undeployment\t%s\t%s\t%s\n' "$$" "$(LC_ALL=C ps -p $$ -o lstart= | sed 's/^ *//')" "$(LC_ALL=C ps -p $$ -o command=)" > "$DEPLOY_OPERATION_LOCK/identity.tsv" || fail '无法保存反部署锁身份。'
}
# 只在主执行层释放自己持有的锁。
release_operation_lock() {
  [ "${ZSH_SUBSHELL:-0}" = 0 ] && [ "${BASH_SUBSHELL:-0}" = 0 ] || return 0
  if [ "$DEPLOY_LOCK_HELD" = 1 ] && [ "$(cat "$DEPLOY_OPERATION_LOCK/owner" 2>/dev/null)" = "$$" ]; then
    [ ! -f "$DEPLOY_OPERATION_LOCK/identity.tsv" ] || rm -- "$DEPLOY_OPERATION_LOCK/identity.tsv"
    rm "$DEPLOY_OPERATION_LOCK/owner" && rmdir "$DEPLOY_OPERATION_LOCK" || true
  fi
  DEPLOY_LOCK_HELD=0
  if [ -n "$UNDEPLOY_HANDOFF_FD" ]; then zsystem flock -u "$UNDEPLOY_HANDOFF_FD" 2>/dev/null || true; UNDEPLOY_HANDOFF_FD=''; fi
  if command -v cleanup_database_reset_tool >/dev/null 2>&1; then cleanup_database_reset_tool; fi
}
# 所有原点对象先整体预检；其中任一被并发改动时，尚未开始清理数据。
preflight_artifacts() {
  local kind target before backup signature current
  while IFS=$'\t' read -r kind target before backup signature; do
    current="$(resource_digest "$target")" || fail "目标包含链接或不能读取：$target"
    local original=absent
    [ "$before" != existing ] || original="$(resource_digest "$DEPLOY_STATE_DIR/$backup")"
    if [ "$current" = "$original" ]; then continue; fi
    if [ "$before" = existing ] && [ -f "$DEPLOY_STATE_DIR/restoring.tsv" ] && grep -Fx "$target" "$DEPLOY_STATE_DIR/restoring.tsv" >/dev/null && [ "$current" = absent ]; then continue; fi
    if [ "$signature" = '-' ]; then
      [ "$current" = absent ] || fail '部署未完整封存该对象，保留现场并停止。'
    else
      [ "$current" = "$signature" ] || fail "部署后资源已改变，保留并停止：$target"
    fi
  done < "$DEPLOY_STATE_DIR/artifacts.tsv"
  local lock_pid="$(cat "$(state_value data_dir)/writer.lock" 2>/dev/null || true)"
  if [ -n "$lock_pid" ]; then
    case "$lock_pid" in *[!0-9]*) fail '文件写锁格式不明，保留数据。';; esac
    ! kill -0 "$lock_pid" 2>/dev/null || fail '仍有文件写入者，不能处理业务数据。'
  fi
}
prepare_operation_directory() {
  umask 077
  BACKUP_ROOT="$(canonical_path "${WB_UNDEPLOY_BACKUP_DIR:-$(dirname "$RUNTIME_ROOT")/UndeploymentBackups}")" || fail '备份目标必须为绝对路径。'
  local protected_target
  for protected_target in "$(state_value data_dir)" "$(state_value key_file)"; do
    case "$BACKUP_ROOT/" in "$protected_target/"*) fail '备份位置不能位于待清理数据或密钥内部。';; esac
    case "$protected_target/" in "$BACKUP_ROOT/"*) fail '备份位置不能包含待清理数据或密钥。';; esac
  done
  case "$BACKUP_ROOT/" in "$RUNTIME_ROOT/"*|"$PROJECT_ENV_DIR/"*|"$PROJECT_DIR/"*) fail '备份／审计目标不能位于待清理目录或项目源码内。';; esac
  if [ -f "$DEPLOY_STATE_DIR/undeploy-operation.tsv" ]; then
    OPERATION_DIR="$(awk -F '\t' '$1=="directory"{print $2}' "$DEPLOY_STATE_DIR/undeploy-operation.tsv")"
    [ "$DATA_ACTION" = "$(awk -F '\t' '$1=="action"{print $2}' "$DEPLOY_STATE_DIR/undeploy-operation.tsv")" ] || fail '存在未完成反部署，请继续同一种数据处理方式。'
    case "$OPERATION_DIR" in "$BACKUP_ROOT"/repair-undeploy.*) ;; *) fail '未完成操作的备份位置与当前配置不符。';; esac
    [ -d "$OPERATION_DIR" ] && [ ! -L "$OPERATION_DIR" ] && [ "$OPERATION_DIR" = "$(canonical_path "$OPERATION_DIR")" ] || fail '未完成操作的恢复目录不可用。'
    return
  fi
  mkdir -p "$BACKUP_ROOT" || fail '备份根不可写。'
  OPERATION_DIR="$(mktemp -d "$BACKUP_ROOT/repair-undeploy.XXXXXXXX")" || fail '无法建立独立操作目录。'
  cp -pR "$DEPLOY_STATE_DIR" "$OPERATION_DIR/DeploymentState" || fail '无法保留私有恢复清单。'
  : > "$OPERATION_DIR/operation.log"
  printf 'directory\t%s\naction\t%s\n' "$OPERATION_DIR" "$DATA_ACTION" > "$DEPLOY_STATE_DIR/undeploy-operation.tsv" || fail '无法保存反部署续跑位置。'
}
# 复制业务资料后再次核对源与副本，防止复制期间变化。
copy_verified() {
  local src="$1" dst="$2" before after
  [ -e "$src" ] || return 0
  before="$(resource_digest "$src")" || fail '源资料包含软链接或无法读取。'
  cp -pR "$src" "$dst" || fail '备份复制失败，原件保留。'
  after="$(resource_digest "$dst")" || fail '备份资料无法核验。'
  [ "$before" = "$after" ] && [ "$before" = "$(resource_digest "$src")" ] || fail '备份内容或复制期间源状态变化，原件保留。'
}
# 只提取顶层字符串摘要，忽略媒体清单里的同名字段；兼容缩进和紧凑JSON。
backup_manifest_sha256() {
  awk '
    BEGIN { depth=0; quoted=0; escaped=0; ended=0; count=0; pending="root" }
    {
      for (i=1; i<=length($0); i++) {
        c=substr($0,i,1)
        if (quoted) {
          if (escaped) { token=token "\\" c; escaped=0; continue }
          if (c=="\\") { escaped=1; continue }
          if (c!="\"") { token=token c; continue }
          quoted=0
          if (depth==1) {
            if (pending=="key") { key=token; pending="colon" }
            else if (pending=="value") {
              if (key=="sha256") { digest=token; count++ }
              pending="comma"
            } else invalid=1
          }
          continue
        }
        if (c ~ /[[:space:]]/) continue
        if (ended) { invalid=1; continue }
        if (c=="\"") { quoted=1; token=""; continue }
        if (c=="{" || c=="[") {
          if (depth==0 && (c!="{" || pending!="root")) invalid=1
          if (depth==1 && (pending!="value" || key=="sha256")) invalid=1
          depth++; stack[depth]=c
          if (depth==1) pending="key"
          continue
        }
        if (c=="}" || c=="]") {
          if (depth<1 || (c=="}" && stack[depth]!="{") || (c=="]" && stack[depth]!="[")) invalid=1
          if (depth==1 && pending!="comma" && pending!="primitive") invalid=1
          depth--
          if (depth==0) ended=1
          else if (depth==1) pending="comma"
          continue
        }
        if (depth!=1) continue
        if (c==":" && pending=="colon") { pending="value"; continue }
        if (c=="," && (pending=="comma" || pending=="primitive")) { pending="key"; continue }
        if (pending=="value" && key!="sha256") { pending="primitive"; continue }
        if (pending!="primitive") invalid=1
      }
      if (quoted) invalid=1
    }
    END {
      if (invalid || quoted || depth!=0 || !ended || count!=1 || length(digest)!=64 || digest ~ /[^0-9a-f]/) exit 1
      print digest
    }
  ' "$1"
}
# 新备份使用独立候选目录；旧检查点仍可引用原来的固定文件。
database_backup_path() {
  local checkpoint="$OPERATION_DIR/database-backup.path" target="$OPERATION_DIR/database.wbbak" parent
  if [ -e "$checkpoint" ] || [ -L "$checkpoint" ]; then
    [ -f "$checkpoint" ] && [ ! -L "$checkpoint" ] || fail '聚合备份检查点不是本操作的普通文件。'
    target="$(cat "$checkpoint")"
    parent="$(dirname "$target")"
    case "$parent" in "$OPERATION_DIR"/database-attempt.*) ;; *) fail '聚合备份检查点超出本操作候选目录。';; esac
    [ "$(dirname "$parent")" = "$OPERATION_DIR" ] && [ -d "$parent" ] && [ ! -L "$parent" ] || fail '聚合备份候选目录归属不明。'
    [ "$(basename "$target")" = database.wbbak ] || fail '聚合备份检查点文件名不符。'
  fi
  [ -f "$target" ] && [ ! -L "$target" ] && [ "$target" = "$(canonical_path "$target")" ] || fail '聚合备份引用缺失或包含未知链接。'
  printf '%s\n' "$target"
}
# 没有绑定摘要的旧凭据只能保留数据或完成不处理数据的反部署。
recorded_postgres_dsn_digest() {
  local expected dsn="$(state_value db_dsn)"
  expected="$(state_value db_dsn_sha256)"
  printf '%s\n' "$expected" | grep -Eq '^[0-9a-f]{64}$' ||
    fail '当前原点未登记 PostgreSQL 连接摘要。请跳过归零，用原配置成功部署一次后再归零。'
  [ -f "$dsn" ] && [ ! -L "$dsn" ] && [ -O "$dsn" ] &&
    [ "$(canonical_path "$dsn")" = "$dsn" ] && [ "$(hash_file "$dsn")" = "$expected" ] ||
    fail 'PostgreSQL 连接配置与已登记摘要不同。请恢复原配置或跳过归零并成功部署一次。'
  printf '%s\n' "$expected"
}
# 反部署和独立归零从归属收据读取存储，旧模式仅用于维护。
run_recorded_storage() {
  local storage dsn pg_digest='' pg_file='' tidb_dsn=''
  storage="$(state_value storage)"
  dsn="$(state_value db_dsn)"
  case "$storage" in
    postgres)
      pg_file="$dsn"
      pg_digest="$(recorded_postgres_dsn_digest)" || return 1
      set -- "$@" -verify-postgres-dsn
      ;;
    tidb) tidb_dsn="$dsn" ;;
    file) ;;
    *) fail '未知登记存储，保留业务资料。' ;;
  esac
  WB_EXPECTED_POSTGRES_DSN_SHA256="$pg_digest" WB_STORAGE_MODE="$storage" WB_POSTGRES_DSN_FILE="$pg_file" WB_TIDB_DSN="$tidb_dsn" WB_REQUIRE_DB_TLS="$(state_value db_tls)" \
    WB_DATA_DIR="$(state_value data_dir)" WB_KEY_FILE="$(state_value key_file)" "$@"
}
# 先配对备份并验证解密结果，再允许清理。
backup_business_data() {
  [ "$DATA_ACTION" = backup ] || return 0
  [ ! -f "$DEPLOY_STATE_DIR/data-clear-started" ] || return 0
  local data="$(state_value data_dir)" key="$(state_value key_file)" binary="${1:-$(state_value binary)}"
  if [ -f "$data/snapshot.enc" ]; then [ -f "$key" ] && [ "$(wc -c < "$key" | tr -d ' ')" = 32 ] || fail '业务快照缺少对应32字节密钥，拒绝删除。'; fi
  if [ -f "$OPERATION_DIR/BACKUP_VERIFIED" ]; then
    [ "$(resource_digest "$data")" = "$(cat "$OPERATION_DIR/data.sha256")" ] && [ "$(resource_digest "$key")" = "$(cat "$OPERATION_DIR/key.sha256")" ] || fail '备份完成后原数据已变化，保留新状态并停止。'
    return
  fi
  [ ! -e "$OPERATION_DIR/Data" ] || rm -r -- "$OPERATION_DIR/Data" || fail '无法重试未完成备份。'
  [ ! -e "$OPERATION_DIR/storage.key" ] || rm -- "$OPERATION_DIR/storage.key" || fail '无法重试密钥备份。'
  copy_verified "$data" "$OPERATION_DIR/Data"
  copy_verified "$key" "$OPERATION_DIR/storage.key"
  if [ "$(state_value storage)" != file ] || [ -f "$data/snapshot.enc" ]; then
    [ -x "$binary" ] && [ -f "$key" ] || fail '缺少可验证应用数据的程序或密钥。'
    local attempt database_backup expected_hash checkpoint
    attempt="$(mktemp -d "$OPERATION_DIR/database-attempt.XXXXXXXX")" || fail '无法建立独立聚合备份候选目录。'
    database_backup="$attempt/database.wbbak"
    run_recorded_storage "$binary" -backup "$database_backup" >> "$OPERATION_DIR/operation.log" 2>&1 || fail '应用备份或密钥解密验证失败；原件及本次候选保留，重试会另建目标。'
    [ -s "$database_backup" ] && [ -s "$database_backup.manifest.json" ] || fail '应用备份或清单缺失；候选保留。'
    expected_hash="$(backup_manifest_sha256 "$database_backup.manifest.json")" || fail '应用备份顶层摘要无效；原件及候选保留。'
    [ "$(hash_file "$database_backup")" = "$expected_hash" ] || fail '应用备份摘要不匹配；原件及候选保留。'
    if [ -e "$OPERATION_DIR/database-backup.path" ] || [ -L "$OPERATION_DIR/database-backup.path" ]; then
      database_backup_path >/dev/null || fail '现有聚合备份检查点归属不明，原件及候选保留。'
    fi
    checkpoint="$(mktemp "$OPERATION_DIR/.database-backup.XXXXXXXX")" || fail '无法建立聚合备份检查点。'
    printf '%s\n' "$database_backup" > "$checkpoint" && mv -- "$checkpoint" "$OPERATION_DIR/database-backup.path" || fail '无法保存已核验聚合备份引用。'
  fi
  resource_digest "$data" > "$OPERATION_DIR/data.sha256" || fail '无法封存已备份源数据状态。'
  resource_digest "$key" > "$OPERATION_DIR/key.sha256" || fail '无法封存已备份密钥状态。'
  printf '%s\n' verified > "$OPERATION_DIR/BACKUP_VERIFIED"
  message "备份已逐项核验：${OPERATION_DIR}；匹配密钥及私有配置须一并保管。"
}
# 按数据阶段检查点处理当前应用数据，失败可原位续跑。
clear_business_data() {
  [ ! -f "$DEPLOY_STATE_DIR/data-cleared" ] || return 0
  : > "$DEPLOY_STATE_DIR/data-clear-started" || fail '无法记录数据处理阶段。'
  local data="$(state_value data_dir)" key="$(state_value key_file)" binary="$(state_value binary)"
  if [ "$(state_value storage)" != file ] && [ ! -f "$DEPLOY_STATE_DIR/database-cleared" ]; then
    local -a clear_backup_args=()
    if [ "$DATA_ACTION" = backup ]; then
      local database_backup
      database_backup="$(database_backup_path)" || fail '无法核对已验证聚合备份引用，数据库保留。'
      clear_backup_args=(-clear-storage-backup "$database_backup")
    fi
    run_recorded_storage "$binary" -clear-storage -confirm-clear-storage "${clear_backup_args[@]}" >> "$OPERATION_DIR/operation.log" 2>&1 || fail '数据库应用清零失败，未继续移除程序或本地数据。'
    : > "$DEPLOY_STATE_DIR/database-cleared" || fail '无法记录数据库处理完成阶段。'
  fi
  [ ! -e "$data" ] || rm -r -- "$data" || fail '移除业务数据失败，恢复依据已保留。'
  [ ! -e "$key" ] || rm -- "$key" || fail '移除匹配密钥失败。'
  rmdir "$(dirname "$key")" 2>/dev/null || true
  : > "$DEPLOY_STATE_DIR/data-cleared" || fail '无法记录数据处理完成阶段。'
}
# 按资源原点及恢复检查点逐项撤回，已恢复对象幂等跳过。
restore_artifacts() {
  local kind target before backup signature
  while IFS=$'\t' read -r kind target before backup signature; do
    local original=absent current
    [ "$before" != existing ] || original="$(resource_digest "$DEPLOY_STATE_DIR/$backup")"
    current="$(resource_digest "$target")" || fail '恢复目标包含未知链接。'
    [ "$current" != "$original" ] || continue
    printf '%s\n' "$target" >> "$DEPLOY_STATE_DIR/restoring.tsv" || fail '无法记录资源恢复检查点。'
    [ ! -e "$target" ] || rm -r -- "$target" || fail '无法撤回本项目资源。'
    if [ "$before" = existing ]; then
      mkdir -p "$(dirname "$target")" && cp -pR "$DEPLOY_STATE_DIR/$backup" "$target" || fail '恢复部署前原件失败；恢复副本保留。'
    fi
    [ "$(resource_digest "$target")" = "$original" ] || fail '恢复后的原件摘要不符，保留清单。'
  done < "$DEPLOY_STATE_DIR/artifacts.tsv"
  local missing_parent
  if [ -f "$DEPLOY_STATE_DIR/missing-parents.tsv" ]; then
    while IFS= read -r missing_parent; do
      case "$missing_parent" in ''|/|"$HOME"|"$PROJECT_DIR") fail '空目录回收清单包含关键根目录。';; esac
      [ "$missing_parent" = "$(canonical_path "$missing_parent")" ] && [ ! -L "$missing_parent" ] || fail '空目录回收路径存在链接或非规范片段。'
      case "$RUNTIME_ROOT/|$PROJECT_ENV_DIR/|$(state_value data_dir)/|$(state_value key_file)/" in *"$missing_parent/"*) ;; *) fail '空目录回收超出原部署路径。';; esac
    done < "$DEPLOY_STATE_DIR/missing-parents.tsv"
    cp -p "$DEPLOY_STATE_DIR/missing-parents.tsv" "$OPERATION_DIR/missing-parents.tsv" || fail '无法保留空目录回收范围。'
  fi
  local initial="$(state_value initial_runtime)" env_was="$(state_value env_was)" projects_was="$(state_value projects_was)" repair_was="$(state_value repair_was)"
  if [ "$LAN_MODE" = 1 ] && [ "$DATA_ACTION" = retain ]; then
    local marker="$RUNTIME_ROOT/.retained-lan-settings.tsv" temporary
    [ ! -L "$marker" ] && { [ ! -e "$marker" ] || [ -f "$marker" ]; } || fail '局域网留存记录路径异常。'
    temporary="$(mktemp "$RUNTIME_ROOT/.retained-lan-settings.XXXXXXXX")" || fail '无法建立局域网资料留存记录。'
    cat "$DEPLOY_STATE_DIR/settings.tsv" > "$temporary" && mv -- "$temporary" "$marker" || fail '无法保存局域网资料留存记录。'
  fi
  rm -r -- "$DEPLOY_STATE_DIR" || fail '无法移除已完成的部署状态。'
  release_operation_lock
  [ "$repair_was" != absent ] || rmdir "$ENV_ROOT/Projects/RepairWorkbench" 2>/dev/null || true
  [ "$projects_was" != absent ] || rmdir "$ENV_ROOT/Projects" 2>/dev/null || true
  [ "$env_was" != absent ] || rmdir "$ENV_ROOT" 2>/dev/null || true
  [ "$initial" != absent ] || rmdir "$RUNTIME_ROOT" 2>/dev/null || true
  if [ -f "$OPERATION_DIR/missing-parents.tsv" ]; then
    while IFS= read -r missing_parent; do rmdir "$missing_parent" 2>/dev/null || true; done < "$OPERATION_DIR/missing-parents.tsv"
  fi
  message '配对反部署完成：数据按所选方式处理，原程序与原有依赖已还原；未改动共享工具及数据库结构。' success
}
# 参数解析集中在固定自述入口前半段，计划模式不等待交互。
parse_options() {
  if [ "$#" = 1 ] && { [ "$1" = --help ] || [ "$1" = -h ]; }; then
    printf '%s\n' '用法：本入口 [--lan] [--check|--plan]；正常运行使用fzf，不支持跳过确认。'
    exit 0
  fi
  while [ "$#" -gt 0 ]; do
    case "$1:$LAN_MODE:$CHECK_MODE:$PLAN_MODE" in
      --lan:0:*) LAN_MODE=1;;
      --check:*:0:0) CHECK_MODE=1;;
      --plan:*:0:0) PLAN_MODE=1;;
      *) printf '%s\n' '未知或重复参数。' >&2; exit 2;;
    esac
    shift
  done
}
# 计划分支只验证结构与路径，完成后退出，不进入写入入口。
handle_readonly_modes() {
  [ "$CHECK_MODE" = 1 ] || [ "$PLAN_MODE" = 1 ] || return 0
  printf '项目：%s\n运行资料：%s\n' "$PROJECT_DIR" "$RUNTIME_ROOT"
  if [ ! -f "$DEPLOY_STATE_DIR/settings.tsv" ]; then printf '%s\n' '未找到部署原点清单；旧环境保留，不执行推测清理。'; exit 0; fi
  validate_state
  printf '存储：%s\n配对程序：%s\n' "$(state_value storage)" "$(state_value binary)"
  printf '%s\n' '计划：fzf确认恢复范围→选择是否归零→如执行则使用独立归零菜单→PID身份停机→锁→恢复原点。只读完成。'
  exit 0
}
# 在停机前完成清单核验、选择器发现与全部执行授权。
prepare_interactive_plan() {
  validate_state || return $?
  select_fzf || return $?
  initialize_database_reset_tool || return $?
  DATA_ACTION=retain
  RESET_BEFORE_UNDEPLOY=0
  if [ -f "$DEPLOY_STATE_DIR/undeploy-operation.tsv" ]; then
    case "$(awk -F '\t' '$1=="action"{print $2}' "$DEPLOY_STATE_DIR/undeploy-operation.tsv")" in
      backup|clear) select_data_action;;
      retain) confirm_undeploy_execution;;
      *) fail '反部署操作记录的数据策略无效。';;
    esac
  else
    local result
    while :; do
      confirm_undeploy_execution || return $?
      result=0
      choose_database_reset_before_undeploy || result=$?
      [ "$result" = 10 ] || return "$result"
    done
  fi
}
# 取得写锁并建立退出清理，随后复查资源并保存可续跑的操作目录。
prepare_undeployment_cleanup() {
  set -o pipefail
  if [ -n "${ZSH_VERSION:-}" ]; then setopt NO_NOMATCH; else trap release_operation_lock EXIT; fi
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
}
initialize_undeployment() {
  prepare_undeployment_cleanup
  acquire_operation_lock
  validate_state
  preflight_artifacts
  if [ "${RESET_BEFORE_UNDEPLOY:-0}" = 1 ]; then
    execute_database_reset
    DATA_ACTION=retain
  fi
  prepare_operation_directory
}
# zsh全局退出陷阱只处理主执行层，命令替换与子Shell不能释放主操作锁。
TRAPEXIT() {
  release_operation_lock
}
# 高层调用展示生命周期，不在编排入口散落参数分支或文件操作。
# BEGIN JOBS_EMBEDDED_TOOLS
# 引导选择与正式版本核验共用这份下载记录。
jobs_deploy_tool_lock() {
  cat <<'JOBS_DEPLOY_LOCK'
tool	os	arch	version	filename	sha256	url	kind
cloudflared	darwin	amd64	2026.10.7	cloudflared-darwin-amd64.tgz	02f3edfd87684dd5b705607688e4eb4b323f6e777b81e7b3a85af556aa356848	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-darwin-amd64.tgz	tar.gz
cloudflared	darwin	arm64	2026.10.7	cloudflared-darwin-arm64.tgz	3586ccf397e98e5f437e60e7c307ca6ac463e110580503af8bb8e6f9ebf831bd	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-darwin-arm64.tgz	tar.gz
cloudflared	linux	amd64	2026.10.7	cloudflared-linux-amd64	1f99fb518b83dec2ba8d870a7cc991d82a77e6196295a3d2754ba17ab9f91872	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-linux-amd64	binary
cloudflared	linux	arm64	2026.10.7	cloudflared-linux-arm64	3df43aedc9ff291d1735b5cb576cb97e0b157488796db2e32b28aecabb445775	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-linux-arm64	binary
cloudflared	windows	amd64	2026.10.7	cloudflared-windows-amd64.exe	2493dbc168923bb3e59e5e7716f71deced92992eea9acd6e9d74f84ac7751343	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-windows-amd64.exe	binary
fzf	darwin	amd64	0.74.5	fzf-0.74.5-darwin_amd64.tar.gz	aca6cab692e6c069e724a43070a448e18586c7c0fdd1139f6d487ec1680599ed	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-darwin_amd64.tar.gz	tar.gz
fzf	darwin	arm64	0.74.5	fzf-0.74.5-darwin_arm64.tar.gz	ada808c7401b9949ce8842274ac16a6b6193fd32dcada396884a6a9a89e5985a	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-darwin_arm64.tar.gz	tar.gz
fzf	freebsd	amd64	0.74.5	fzf-0.74.5-freebsd_amd64.tar.gz	a1740d86e8e061d99d13925ba85432948d23d9cf9d0a9d0f7ab547931a2d6fdb	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-freebsd_amd64.tar.gz	tar.gz
fzf	linux	amd64	0.74.5	fzf-0.74.5-linux_amd64.tar.gz	d47d7f882972c7d674dbbba998ffa4116e68379616ffac7695d0671e9a722c5f	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-linux_amd64.tar.gz	tar.gz
fzf	linux	arm64	0.74.5	fzf-0.74.5-linux_arm64.tar.gz	cf058001da21724a469b714a29cf4aab9cbe860d218a0d6c1b5b661efad7784c	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-linux_arm64.tar.gz	tar.gz
fzf	windows	amd64	0.74.5	fzf-0.74.5-windows_amd64.zip	01f854ec8b9b47c99a7d78023638f7d2056cfb0af56b72dabd112032eed3993e	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-windows_amd64.zip	zip
fzf	windows	arm64	0.74.5	fzf-0.74.5-windows_arm64.zip	45d8f69b7660ac0c59118c9ccaccdea305d56fdd74a3599aa357cbb374ebd61e	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-windows_arm64.zip	zip
go	darwin	amd64	1.27.3	go1.27.3.darwin-amd64.tar.gz	b6f8e931e4ab497fcde6da8ae4499a58f9d258e55c8a80824a516eae5950a750	https://go.dev/dl/go1.27.3.darwin-amd64.tar.gz	tar.gz
go	darwin	arm64	1.27.3	go1.27.3.darwin-arm64.tar.gz	dd3908cf20959d798c1e06ebe5b72213f0505ce01373b40ce3110975a6cd99c2	https://go.dev/dl/go1.27.3.darwin-arm64.tar.gz	tar.gz
go	freebsd	amd64	1.27.3	go1.27.3.freebsd-amd64.tar.gz	c15c88d07d6b2d2db5df7b65d9b9c73d631ac4e787da04e2bef2a5b6952c2cbb	https://go.dev/dl/go1.27.3.freebsd-amd64.tar.gz	tar.gz
go	freebsd	arm64	1.27.3	go1.27.3.freebsd-arm64.tar.gz	cca2dd0aa1cf6df18df55762ee9fe6ee31c77ebcfc51e8c635d333e14aa9e2c1	https://go.dev/dl/go1.27.3.freebsd-arm64.tar.gz	tar.gz
go	linux	amd64	1.27.3	go1.27.3.linux-amd64.tar.gz	65efbc80fdc1fa2cd2631cad5b481777a68e8725f34e89f50fc6ac714e379b40	https://go.dev/dl/go1.27.3.linux-amd64.tar.gz	tar.gz
go	linux	arm64	1.27.3	go1.27.3.linux-arm64.tar.gz	a06e99309dbcbdca1a8ccd2282c3ee146e55930886e26b4f1193269587165f49	https://go.dev/dl/go1.27.3.linux-arm64.tar.gz	tar.gz
go	windows	amd64	1.27.3	go1.27.3.windows-amd64.zip	f26081f438319757f8a1b46d7d0b2c5ec7583d4038e485e0aa725cfde7885fff	https://go.dev/dl/go1.27.3.windows-amd64.zip	zip
go	windows	arm64	1.27.3	go1.27.3.windows-arm64.zip	c507872ff21f8a7cd3c1c217b059c6f7271a4a9d8e692810ef9dd3e1f601197c	https://go.dev/dl/go1.27.3.windows-arm64.zip	zip
JOBS_DEPLOY_LOCK
}
# END JOBS_EMBEDDED_TOOLS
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

# BEGIN JOBS_EMBEDDED_RESET
# 脚本自述：维修平台数据库归零。
# 用 fzf 选择归零方式及备份位置；跳过备份须输入大写 YES。
# 由当前脚本直接调用，复用配对部署记录和锁。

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
    --disabled --no-sort --no-multi --layout=reverse --border \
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
  row="$(jobs_deploy_tool_lock | awk -F '\t' -v os="$EXPECTED_OS" -v arch="$arch" '$1=="go" && $2==os && $3==arch {print; exit}')" || fail '无法读取 Go 发行包锁定清单。'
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
  source="$PROJECT_DIR/项目代码/服务端代码/后端代码"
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

# END JOBS_EMBEDDED_RESET

main() {
  if [ "${1:-}" = --reset-database ]; then
    shift
    if [ "$#" = 1 ] && { [ "$1" = --help ] || [ "$1" = -h ]; }; then
      printf '%s\n' '用法：数据库数据归零 [--lan]；用 fzf 的方向键选择，回车确认，Esc 取消。'
      return 0
    fi
    case "$#:${1:-}" in 0:|1:--lan) ;; *) fail '未知归零参数。';; esac
    parse_options "$@"
    prepare_context
    initialize_database_reset_tool
    run_database_reset
    return
  fi
  show_script_intro_and_wait "$@" # 先展示固定自述，正常入口等待确认。
  prepare_context # 由脚本位置解析项目和机器路径。
  handle_readonly_modes # 只读检查／计划完成后直接退出。
  local result
  while :; do
    result=0
    prepare_interactive_plan || result=$?
    case "$result" in
      10) show_script_intro_and_wait "$@" ;;
      0) break ;;
      130) return 0 ;;
      *) return "$result" ;;
    esac
  done
  prepare_undeployment_cleanup
  acquire_undeploy_handoff # 与再次部署的停旧／换锁过程串行。
  validate_state # 用户确认后重新检查实例归属和清单。
  if [ "${RESET_BEFORE_UNDEPLOY:-0}" = 1 ]; then
    [ "$(hash_file "$DEPLOY_STATE_DIR/settings.tsv")" = "$RESET_SETTINGS_HASH" ] || fail '归零选择期间部署配置已变化，请重试。'
    prepare_database_reset_binary
  elif [ "$DATA_ACTION" != retain ] && [ "$(state_value storage)" = postgres ] && [ ! -f "$DEPLOY_STATE_DIR/database-cleared" ]; then
    recorded_postgres_dsn_digest >/dev/null || exit 1
  fi
  stop_recorded_processes # 仅停止身份匹配的本项目进程。
  initialize_undeployment # 串行写操作，复查资源及恢复依据。
  if [ "$DATA_ACTION" != retain ]; then
    backup_business_data # 继续已登记的旧反部署事务。
    clear_business_data
  fi
  restore_artifacts # 撤回新增对象，恢复原件并保留操作记录。
}
main "$@"
