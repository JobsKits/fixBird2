#!/bin/zsh
# 脚本自述：
# - 核心用途：用 fzf 选择仅本机、Wi-Fi 真机联调、内网穿透或服务器部署。
# - 外网访问：本地模式回车确认后生成公开演示链接，无需邮箱或确认词；显示前台与管理后台网页二维码，仅用合成数据。
# - 影响范围：缺失公共工具下载到机器环境；运行资料留在本项目独立用户目录；不注册服务、不改全局PATH或防火墙。
# - 显示：阶段耗时在交互终端原行刷新，行尾旋转。关窗提醒只在确认后显示一次。
# - 运行提示：先回车确认再选择模式；Esc取消；Ctrl+C停止本次子进程并保留数据。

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
jobs_url_format() {
  LC_ALL=en_US.UTF-8 JOBS_UPDATE_STREAM_LOG_FILE="${3:-}" JOBS_UPDATE_STREAM_OUTPUT_FILE="${4:-}" \
    /usr/bin/awk -v color="${1:-0}" -v lines="${2:-1}" '
    # URL 范围只在展示文本上识别；不会改写真实请求或输出数据。
    function urlInit() {
      urlPattern = "[A-Za-z][A-Za-z0-9+.-]*://[^[:space:]<>\"" sprintf("%c", 39) esc "]+"
      urlPunctuationCount = split("，|。|；|：|！|？|、|（|）|【|】|《|》|「|」|『|』|“|”|‘|’|｜", urlPunctuation, "\\|")
    }
    function urlCount(value, token, total, idx) {
      total = 0
      for (idx = 1; idx <= length(value); idx++) if (substr(value, idx, 1) == token) total++
      return total
    }
    function urlTrim(value, idx, at, last) {
      for (idx = 1; idx <= urlPunctuationCount; idx++) {
        at = index(value, urlPunctuation[idx])
        if (at) value = substr(value, 1, at - 1)
      }
      while (length(value)) {
        last = substr(value, length(value), 1)
        if (index(".,;:!?", last) > 0 || (last == ")" && urlCount(value, ")") > urlCount(value, "(")) ||
            (last == "]" && urlCount(value, "]") > urlCount(value, "[")) || (last == "}" && urlCount(value, "}") > urlCount(value, "{"))) {
          value = substr(value, 1, length(value) - 1)
        } else break
      }
      return value
    }
    function urlClean(value, preserve, output, token, start, size) {
      gsub(esc "\\][^" esc sprintf("%c", 7) "]*(" sprintf("%c", 7) "|" esc "\\\\)", "", value)
      output = ""
      while (match(value, esc "\\[[0-?]*[ -/]*[@-~]")) {
        start = RSTART; size = RLENGTH; token = substr(value, start, size)
        output = output substr(value, 1, start - 1)
        if (preserve && token ~ /m$/) output = output token
        value = substr(value, start + size)
      }
      return output value
    }
    # 保存原 SGR 的有效序列；RGB 中的零值不能误认为整体复位。
    function urlTrack(tokens, token, code, idx, total, reset, fields) {
      while (match(tokens, esc "\\[[0-9;:]*m")) {
        token = substr(tokens, RSTART, RLENGTH)
        tokens = substr(tokens, RSTART + RLENGTH)
        code = substr(token, 3, length(token) - 3); reset = (code == "")
        total = split(code, fields, ";")
        for (idx = 1; idx <= total; idx++) {
          if (fields[idx] == "0") reset = 1
          if ((fields[idx] == "38" || fields[idx] == "48" || fields[idx] == "58") && idx < total) {
            if (fields[idx + 1] == "2") idx += 4
            else if (fields[idx + 1] == "5") idx += 2
          }
        }
        if (reset) urlActive = ""
        urlActive = urlActive token
      }
    }
    # 按可见字符映射 SGR，下载出口链接用蓝下划线，其余链接用绿下划线。
    function urlRender(value, output, visible, rest, key, at, size, token, idx, offset, url, inURL) {
      value = urlClean(value, color)
      if (!color) return value
      for (key in urlStyles) delete urlStyles[key]
      for (key in urlStarts) delete urlStarts[key]
      for (key in urlEnds) delete urlEnds[key]
      visible = ""; rest = value
      while (match(rest, esc "\\[[0-9;:]*m")) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        visible = visible substr(rest, 1, at - 1)
        urlStyles[length(visible) + 1] = urlStyles[length(visible) + 1] token
        rest = substr(rest, at + size)
      }
      visible = visible rest; rest = visible; offset = 0
      while (match(rest, urlPattern)) {
        at = RSTART; size = RLENGTH; url = urlTrim(substr(rest, at, size))
        urlStarts[offset + at] = (substr(visible, 1, offset + at - 1) ~ /下载出口 [^[:space:]]+ · $/ ? "[34;4m" : "[32;4m")
        urlEnds[offset + at + length(url) - 1] = 1
        offset += at + length(url) - 1; rest = substr(visible, offset + 1)
      }
      for (key in exitStarts) delete exitStarts[key]
      for (key in exitEnds) delete exitEnds[key]
      rest = visible; offset = 0
      while (match(rest, /(退出码|退出状态码|[Ee]xit [Cc]ode|命令返回)[[:space:]:=：为]*-?[0-9]+/)) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        match(token, /-?[0-9]+$/); token = substr(token, RSTART)
        offset += at + size - 1
        exitStarts[offset - length(token) + 1] = (token + 0 == 0 ? "[1;32m" : "[1;31m")
        exitEnds[offset] = 1; rest = substr(visible, offset + 1)
      }
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc inURL
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { inURL = urlStarts[idx]; output = output esc inURL }
        if (!inURL && idx in exitStarts) output = output esc exitStarts[idx]
        output = output substr(visible, idx, 1)
        if (!inURL && idx in exitEnds) output = output esc "[0m" urlActive
        if (idx in urlEnds) { output = output esc "[0m" urlActive; inURL = 0 }
      }
      return output
    }
    BEGIN {
      esc = sprintf("%c", 27); first = 1; urlInit()
      logFile = ENVIRON["JOBS_UPDATE_STREAM_LOG_FILE"]
      outputFile = ENVIRON["JOBS_UPDATE_STREAM_OUTPUT_FILE"]
      if (logFile != "") { printf "%s", "" >> logFile; fflush(logFile) }
      if (outputFile != "") { printf "%s", "" >> outputFile; fflush(outputFile) }
    }
    {
      if (lines == 2) {
        if (!first) printf "%s\n", urlRender(pending)
        pending = $0; first = 0
      } else {
        if (!lines && !first) printf "\n"
        if (!color || logFile != "" || outputFile != "") clean = urlClean($0, 0)
        if (logFile != "") { print clean >> logFile; fflush(logFile) }
        if (outputFile != "") { print clean >> outputFile; fflush(outputFile) }
        printf "%s", (color ? urlRender($0) : clean)
        if (lines) printf "\n"
        fflush()
        first = 0
      }
    }
    END {
      if (lines == 2 && !first) {
        sub(sprintf("%c", 1) "$", "", pending)
        printf "%s", urlRender(pending)
      }
    }
  '
}
# JOBS_INPUT_CHOICE_STYLE_END

SCRIPT_ENTRY="$0"
PROJECT_DIR=""
ENV_ROOT=""
RUNTIME_ROOT=""
MIGRATED_POSTGRES_PROFILE=0
PLATFORM_LABEL=""
SCRIPT_PATH=""
LOG_FILE=""
DEPLOY_STAGE_PID=""
DEPLOY_STAGE_INFO=""
DEPLOY_STARTED=""
CHECK_MODE=0
PLAN_MODE=0
PLAN_TARGET=""
DEPLOY_MODE=""
GO_EXECUTABLE=""
FZF_EXECUTABLE=""
CLOUDFLARED_EXECUTABLE=""
TOOL_RESULT=""
PLATFORM_OS=""
PLATFORM_ARCH=""
API_PID=""
TUNNEL_PID=""
BROWSER_MENU_PID=""
BROWSER_MENU_PAUSED=0
DEPLOYMENT_RESULT_SHOWN=0
PUBLIC_URL=""
LAN_ADDR=""
LAN_URL=""
ISOLATED_DEBUG_RUNTIME=0
QR_BINARY=""
QR_PAGE=""
QR_GENERATION=0
WORKBENCH_BINARY=""
RUN_DIR=""
SELECTION_DIR=""
OUTPUT_COLOR=0
EXPECTED_OS="darwin"
EXPECTED_DISTRO=""
DEPLOY_STATE_DIR=""
DEPLOY_OPERATION_LOCK=""
DEPLOY_LOCK_HELD=0
PROJECT_ENV_DIR=""
MISSING_RUNTIME_PARENTS=""
RUNTIME_EXISTED=absent
DEPLOY_HANDOFF_FD=""
GUARDIAN_PID=""
DEPLOY_OWNER_PID=""
CLEANUP_RUNNING=0

# 根据脚本真实位置向上寻找本项目，不依赖启动工作目录。
prepare_display_context() {
  local current="$SCRIPT_ENTRY" parent target guard=0
  case "$current" in /*) ;; *) current="$(pwd)/$current";; esac
  while [ -L "$current" ]; do
    [ "$guard" -lt 16 ] || { printf '%s\n' '入口软链接层数异常。' >&2; exit 1; }
    parent="$(cd -P "$(dirname "$current")" && pwd)" || exit 1
    target="$(readlink "$current")" || exit 1
    case "$target" in /*) current="$target";; *) current="$parent/$target";; esac
    guard=$((guard + 1))
  done
  parent="$(cd -P "$(dirname "$current")" && pwd)" || exit 1
  SCRIPT_PATH="$parent/$(basename "$current")"
  while [ "$parent" != / ]; do
    if [ -f "$parent/项目代码/服务端代码/后端代码/go.mod" ] && [ -d "$parent/项目代码/服务端代码/后端代码/cmd/workbench" ]; then PROJECT_DIR="$parent"; break; fi
    parent="$(dirname "$parent")"
  done
  [ -n "$PROJECT_DIR" ] || { printf '%s\n' '找不到完整维修项目：项目代码/服务端代码/后端代码/go.mod。' >&2; exit 1; }
  resolve_machine_paths
  LOG_FILE="${TMPDIR:-/tmp}/维修部署-$$.log"
  if [ -t 1 ] && jobs_prompt_color_ready; then OUTPUT_COLOR=1; fi
}
# 只读解析机器公共环境与本项目运行资料，不依赖启动工作目录。
resolve_machine_paths() {
  local environment_default runtime_default
  case "$(uname -s)" in
    Darwin)
      PLATFORM_LABEL="MacOS"
      environment_default="$HOME/Library/Caches/JobsSoftwareEnvironments"
      runtime_default="$HOME/Library/Application Support/JobsSoftwareProjects/RepairWorkbench/Runtime";;
    Linux)
      PLATFORM_LABEL="Linux"
      environment_default="${XDG_CACHE_HOME:-$HOME/.cache}/JobsSoftwareEnvironments"
      runtime_default="${XDG_STATE_HOME:-$HOME/.local/state}/JobsSoftwareProjects/RepairWorkbench/Runtime";;
    *) printf '%s\n' '无法解析本平台机器环境目录。' >&2; exit 1;;
  esac
  ENV_ROOT="${WB_ENV_ROOT:-$environment_default}"
  RUNTIME_ROOT="${WB_RUNTIME_DIR:-$runtime_default}"
  case "$ENV_ROOT" in /*) ;; *) printf '%s\n' 'WB_ENV_ROOT必须是机器环境绝对路径。' >&2; exit 1;; esac
  case "$RUNTIME_ROOT" in /*) ;; *) printf '%s\n' 'WB_RUNTIME_DIR必须是运行资料绝对路径。' >&2; exit 1;; esac
  case "$ENV_ROOT" in "$PROJECT_DIR"|"$PROJECT_DIR"/*) printf '%s\n' '公共工具环境不能位于项目源码目录。' >&2; exit 1;; esac
}
# 显示运行时固定自述，检查和计划模式保持严格只读。
show_script_intro_and_wait() {
  prepare_display_context
  parse_options "$@"
  display_line '1;32' '================ 维修平台双模式部署 ================'
  display_line '0;32' '本地可选 Web 调试、局域网或回环。公网演示仅限合成数据，公开前单独确认。'
  display_line '0;32' '服务器模式仅启动后端。按需准备工具和项目缓存，不修改系统服务或防火墙。'
  display_line '0;32' '启动后可打开地址或离线扫码页。Ctrl+C 结束本轮服务并保留数据。'
  display_line '0;32' "日志：$LOG_FILE（正常确认后才创建）；--check／--plan不写日志。"
  if [ "$CHECK_MODE" = 1 ] || [ "$PLAN_MODE" = 1 ]; then return 0; fi
  [ -t 0 ] && [ -t 1 ] || { printf '%s\n' '没有交互终端；正常部署必须在终端使用fzf。只读审阅用--check或--plan。' >&2; exit 1; }
  local intro_input
  while true; do
    jobs_prompt_render '按回车继续，Ctrl+C 取消。' >&2
    IFS= read -r intro_input || exit 130
    [[ -z "$intro_input" ]] && break
  done
}
# 仅接受无副作用的检查／计划选项，不提供绕过正常选择的模式参数。
parse_options() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --check) CHECK_MODE=1;;
      --plan) PLAN_MODE=1;;
      --mode) shift; [ "$#" -gt 0 ] || { printf '%s\n' '--mode缺少值。' >&2; exit 2; }; PLAN_TARGET="$1";;
      --help|-h) printf '%s\n' '用法：入口 [--check | --plan [--mode private|lan|local|server]]；正常运行必须交互选择。'; exit 0;;
      *) printf '未知参数：%s\n' "$1" >&2; exit 2;;
    esac
    shift
  done
  if [ -n "$PLAN_TARGET" ] && [ "$PLAN_MODE" != 1 ]; then printf '%s\n' '--mode只用于--plan，不能跳过fzf。' >&2; exit 2; fi
  case "$PLAN_TARGET" in ''|private|lan|local|server) ;; *) printf '%s\n' '计划模式只接受private、lan、local或server。' >&2; exit 2;; esac
}
# 将指定样式的文本显示到终端，并在日志已经建立后追加纯文本记录。
display_line() {
  printf '\033[%sm%s\033[0m\n' "$1" "$2" | jobs_url_format "$OUTPUT_COLOR" 1
}
# 进度只写终端。普通消息一次写完整行，先清除同一行的上一帧。
log_message() {
  local log_file='' line color=0
  if [ -n "$RUN_DIR" ]; then log_file="$LOG_FILE"; fi
  if [ -t 1 ] && jobs_prompt_color_ready; then color=1; fi
  if [ -n "$DEPLOY_STAGE_PID" ] && [ "$color" = 1 ]; then
    line="$(printf '\033[%sm%s\033[0m\n' "$1" "$2" | jobs_url_format "$color" 1 "$log_file")" || return 1
    printf '\r\033[2K%s\n' "$line"
  else
    printf '\033[%sm%s\033[0m\n' "$1" "$2" | jobs_url_format "$color" 1 "$log_file"
  fi
}
# 外部工具的正常输出逐行保留，归档采样只在结束后记最后一个真实值。
deploy_stage_output() {
  local row snapshot=''
  while IFS= read -r row || [ -n "$row" ]; do
    case "$row" in
      '后端依赖｜归档已缓存 '*)
        snapshot="$row"
        if [ -n "$DEPLOY_STAGE_INFO" ]; then
          printf '%s\n' "模块 ${row%已用 *}" > "$DEPLOY_STAGE_INFO" || return 1
        fi
        continue ;;
    esac
    if [ -n "$snapshot" ]; then
      [ -z "$DEPLOY_STAGE_INFO" ] || : > "$DEPLOY_STAGE_INFO"
      printf '%s\n' "$snapshot" >> "$LOG_FILE" || return 1
      snapshot=''
    fi
    printf '%s\n' "$row" >> "$LOG_FILE" || return 1
    if [ -n "$DEPLOY_STAGE_PID" ] && [ -t 1 ]; then
      printf '\r\033[2K%s\n' "$row" || return 1
    else
      printf '%s\n' "$row" || return 1
    fi
  done
  if [ -n "$snapshot" ]; then printf '%s\n' "$snapshot" >> "$LOG_FILE" || return 1; fi
  return 0
}
# 独立计时，阻塞的网络请求也能刷新。窄窗口按字节上界退到短文案，避免覆盖下一行。
start_deploy_stage_timer() {
  local stage="$1" start="$2"
  [ -z "$DEPLOY_STAGE_PID" ] && [ "$OUTPUT_COLOR" = 1 ] && [ -t 1 ] && jobs_prompt_color_ready || return 0
  DEPLOY_STAGE_INFO="$(mktemp "$RUN_DIR/active-progress.XXXXXXXX")" || return 0
  (
    trap - EXIT
    local pulse='' tick=0 spin line detail file size elapsed width LC_ALL=C
    trap 'if [ -n "$pulse" ]; then kill "$pulse" 2>/dev/null; wait "$pulse" 2>/dev/null; fi; exit 0' TERM INT HUP
    while kill -0 "$$" 2>/dev/null; do
      sleep 0.2 &
      pulse=$!
      wait "$pulse" || exit 0
      pulse=''
      kill -0 "$$" 2>/dev/null || exit 0
      case $((tick % 4)) in 0) spin='|';; 1) spin='/';; 2) spin='-';; 3) spin='\';; esac
      tick=$((tick + 1))
      width="$(stty size 2>/dev/null <&8)" || width=''
      width="${width##* }"
      case "$width" in ''|0|*[!0-9]*) width="${COLUMNS:-80}";; esac
      case "$width" in ''|0|*[!0-9]*) width=80;; esac
      elapsed=$((SECONDS - start))
      detail=''
      if [ -s "$DEPLOY_STAGE_INFO" ] && IFS= read -r detail < "$DEPLOY_STAGE_INFO"; then
        case "$detail" in
          '下载 '*)
            file="${detail#下载 }"
            detail=''
            if [ -f "$file" ] && [ ! -L "$file" ]; then
              size="$(wc -c < "$file" 2>/dev/null)" || size=''
              case "${size// /}" in ''|*[!0-9]*) ;; *) detail="${size// /} B";; esac
            fi ;;
          '模块 '*) detail="${detail#模块 后端依赖｜归档已缓存 }"; detail="${detail%，}";;
          *) detail='';;
        esac
      fi
      line="进行中｜$stage${detail:+｜$detail}｜已用 $elapsed 秒 $spin"
      if [ "${#line}" -ge "$width" ]; then line="$stage${detail:+ $detail} ${elapsed}s $spin"; fi
      if [ "${#line}" -ge "$width" ]; then line="${detail:+$detail }${elapsed}s $spin"; fi
      if [ "${#line}" -ge "$width" ]; then line="${elapsed}s $spin"; fi
      if [ "${#line}" -ge "$width" ]; then line="$spin"; fi
      [ "$width" -gt 1 ] && printf '\r\033[2K%s' "$line"
    done
  ) 8>&1 &
  DEPLOY_STAGE_PID=$!
}
stop_deploy_stage_timer() {
  if [ -n "$DEPLOY_STAGE_PID" ]; then
    kill -TERM "$DEPLOY_STAGE_PID" 2>/dev/null || true
    wait "$DEPLOY_STAGE_PID" 2>/dev/null || true
    DEPLOY_STAGE_PID=''
    if [ -t 1 ]; then printf '\r\033[2K'; fi
    rm -f -- "$DEPLOY_STAGE_INFO"
    DEPLOY_STAGE_INFO=''
  fi
}
run_deploy_stage() {
  local name="$1" started="$SECONDS" result
  shift
  log_message '1;36' "开始｜${name}；Ctrl+C 取消本轮。"
  start_deploy_stage_timer "$name" "$started"
  "$@"
  result=$?
  stop_deploy_stage_timer
  if [ "$result" = 0 ]; then
    log_message '1;32' "完成｜${name}｜用时 $((SECONDS - started)) 秒。"
  else
    log_message '1;31' "未完成｜${name}｜用时 $((SECONDS - started)) 秒，退出码 ${result}。"
  fi
  return "$result"
}
finish_deploy_timing() {
  [ -n "$DEPLOY_STARTED" ] || return 0
  log_message '1;36' "本轮部署用时 $((SECONDS - DEPLOY_STARTED)) 秒。"
  DEPLOY_STARTED=''
}

# 在当前执行层明确失败并触发本次子进程清理。
fail() { log_message '1;31' "✖ $1"; exit "${2:-1}"; }
# 识别实际系统与CPU架构，拒绝错误平台包。
detect_platform() {
  case "$(uname -s)" in Darwin) PLATFORM_OS=darwin;; Linux) PLATFORM_OS=linux;; *) printf '%s\n' '此入口仅支持MacOS或Linux。' >&2; exit 1;; esac
  [ "$PLATFORM_OS" = "$EXPECTED_OS" ] || { printf '当前平台不匹配本入口：需要%s，实际%s。\n' "$EXPECTED_OS" "$PLATFORM_OS" >&2; exit 1; }
  if [ "$PLATFORM_OS" = linux ]; then
    local actual_id
    actual_id="$(awk -F= '$1=="ID"{gsub(/"/,"",$2);print $2;exit}' /etc/os-release 2>/dev/null)"
    [ "$actual_id" = "$EXPECTED_DISTRO" ] || { printf '发行版不匹配：需要%s，实际%s；请使用本系统目录入口。\n' "$EXPECTED_DISTRO" "${actual_id:-unknown}" >&2; exit 1; }
  fi
  case "$(uname -m)" in x86_64|amd64) PLATFORM_ARCH=amd64;; arm64|aarch64) PLATFORM_ARCH=arm64;; *) printf '%s\n' '未提供此CPU架构的锁定工具。' >&2; exit 1;; esac
}
# 执行不下载不写入的路径与锁定清单结构检查。
handle_readonly_modes() {
  if [ "$CHECK_MODE" != 1 ] && [ "$PLAN_MODE" != 1 ]; then return 0; fi
  detect_platform
  if [ -n "$PLAN_TARGET" ]; then
    DEPLOY_MODE="$PLAN_TARGET"
    configure_lan_runtime
  fi
  printf '项目：%s\n系统：%s/%s\n' "$PROJECT_DIR" "$PLATFORM_OS" "$PLATFORM_ARCH"
  printf '公共环境：%s\n运行资料：%s\n' "$ENV_ROOT" "$RUNTIME_ROOT"
  [ -f "$PROJECT_DIR/项目代码/大前端代码/PC／Web端代码/Web/维修工作台/index.html" ] || { printf '%s\n' '缺少Web页面。' >&2; exit 1; }
  jobs_deploy_tool_lock | awk -F '\t' 'NR > 1 && NF == 8 && length($6) == 64 { ok=1 } END { exit !ok }' || { printf '%s\n' '缺少工具锁定清单。' >&2; exit 1; }
  printf '%s\n' '模式：仅本机、局域网真机联调和公网穿透的本地入口均为 HTTPS；服务器模式使用回环 HTTP。'
  printf '计划选择：%s\n' "${PLAN_TARGET:-由正常运行fzf选择}"
  printf '%s\n' '正常流程：确认→引导fzf并选择模式→引导Go编译解析器→核对官方稳定工具，健康旧版可选升级→报告当前模块路径候选，后端可选升级且仅回归通过后写锁→readonly构建新二进制→本机health→必要隧道→fzf选地址打开浏览器并持续监控→退出清理。'
  printf '%s\n' '只读完成：没有下载、缓存/配置/日志写入、构建、业务启动或公网连接。'
  exit 0
}
# 菜单引导使用临时目录，直到选定并确认访问范围才进入对应运行目录。
initialize_deploy_selection() {
  set -o pipefail
  setopt NO_NOMATCH
  umask 077
  detect_platform
  (set -C; : > "$LOG_FILE") 2>/dev/null || { printf '%s\n' '无法独占创建部署日志；已有同名文件时不会覆盖或跟随软链接。' >&2; exit 1; }
  SELECTION_DIR="$(mktemp -d "${TMPDIR:-/tmp}/repair-deploy-selection.XXXXXXXX")" || fail '无法创建本次菜单引导目录。'
  RUN_DIR="$SELECTION_DIR"
  trap 'exit 129' HUP
  trap 'exit 130' INT
  trap 'exit 143' TERM
}
# 选定范围后，建立归属对应的会话与缓存路径。
initialize_runtime() {
  [ ! -L "$RUNTIME_ROOT" ] || fail '运行资料目录是软链接；请先核对真实目录。'
  [ ! -L "$ENV_ROOT" ] || fail '机器环境目录是软链接；请先核对真实目录。'
  RUNTIME_ROOT="$(deploy_state_path "$RUNTIME_ROOT")" || fail '运行资料目录无效。'
  ENV_ROOT="$(deploy_state_path "$ENV_ROOT")" || fail '机器环境目录无效。'
  local runtime_parent="$RUNTIME_ROOT"
  while [ ! -e "$runtime_parent" ]; do
    if [ -z "$MISSING_RUNTIME_PARENTS" ]; then MISSING_RUNTIME_PARENTS="$runtime_parent"; else MISSING_RUNTIME_PARENTS="$MISSING_RUNTIME_PARENTS
$runtime_parent"; fi
    runtime_parent="$(dirname "$runtime_parent")"
  done
  [ ! -e "$RUNTIME_ROOT" ] || RUNTIME_EXISTED=existing
  mkdir -p "$RUNTIME_ROOT" || fail '无法创建项目运行目录。'
  local session
  session="$(mktemp -d "$RUNTIME_ROOT/deploy-session.XXXXXXXX")" || fail '无法原子创建本次运行目录。'
  RUN_DIR="$session"
  PROJECT_ENV_DIR="$(deploy_project_cache)"
  DEPLOY_STATE_DIR="$RUNTIME_ROOT/deploy-state"
  DEPLOY_OPERATION_LOCK="$RUNTIME_ROOT/.deployment-operation.lock"
  DEPLOY_OWNER_PID="$$"
}
# 仅终止本次启动并仍属于本次作业的后端与隧道进程。
cleanup() {
  [ "${ZSH_SUBSHELL:-0}" = 0 ] && [ "${BASH_SUBSHELL:-0}" = 0 ] || return 0
  [ "$CLEANUP_RUNNING" = 0 ] || return 0
  CLEANUP_RUNNING=1
  trap '' HUP INT TERM
  stop_deploy_stage_timer
  finish_deploy_timing
  cleanup_dependency_commands
  local role child started command
  if [ "$DEPLOY_LOCK_HELD" = 1 ] && [ -f "$DEPLOY_STATE_DIR/processes.tsv" ]; then
    while IFS=$'\t' read -r role child started command; do
      case "$role" in backend|tunnel|menu|guardian) deploy_state_stop_identity "$child" "$started" "$command" || true;; esac
    done < "$DEPLOY_STATE_DIR/processes.tsv"
  fi
  BROWSER_MENU_PID=""; API_PID=""; TUNNEL_PID=""
  expire_access_qr
  cleanup_lan_private_keys
  if [ "$DEPLOY_LOCK_HELD" = 0 ] && [ "$RUN_DIR" != "$SELECTION_DIR" ]; then rmdir "$RUN_DIR" 2>/dev/null || true; fi
  deploy_state_finish
  deploy_state_release_handoff
  if [ -n "$SELECTION_DIR" ]; then rm -r -- "$SELECTION_DIR" || true; fi
}
# zsh的函数内EXIT陷阱会随函数返回触发；全局定义才能覆盖整次会话。
TRAPEXIT() {
  [ "${ZSH_SUBSHELL:-0}" = 0 ] || return 0
  if [ -n "$RUN_DIR" ]; then cleanup; fi
}
# 计算SHA256，不引入额外语言运行时。
hash_file() {
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{print $1}';
  elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}';
  else fail '缺少系统SHA256工具，不能跳过下载校验。'; fi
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
  if [ -n "$2" ] && [ -t 2 ] && jobs_prompt_color_ready; then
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

# 官方归档逐次有界获取；网络故障持续重试，摘要/权限/来源错误直接停止。
download_verified() {
  local routed=''
  local source_url="$1" target_file="$2" expected="$3" actual code http_code delay=1 transfer_log="$2.transfer.log"
  case "$source_url" in https://*) ;; *) fail '官方来源必须为HTTPS。';; esac
  log_message '0;34' "来源｜$source_url"
  log_message '0;34' "目标｜$target_file"
  while :; do
    if [ -f "$target_file.part" ] && [ "$(hash_file "$target_file.part")" = "$expected" ]; then mv "$target_file.part" "$target_file" || fail '无法保存校验后的归档。'; return 0; fi
    if [ -z "$routed" ]; then
      jobs_archive_source "$source_url" || return $?
      source_url="$JOBS_ARCHIVE_URL" routed=1
    fi
    code=0; http_code=''
    if command -v curl >/dev/null 2>&1; then
      run_dependency_command "$target_file.http" curl -q --proto '=https' --proto-redir '=https' --fail --location --silent --show-error --connect-timeout 10 --max-time 240 --speed-limit "$JOBS_ARCHIVE_SPEED" --speed-time "$JOBS_ARCHIVE_SECONDS" --continue-at - --write-out '%{http_code}' --output "$target_file.part" "$source_url" || code=$?
      http_code="$(cat "$target_file.http" 2>/dev/null)"
      [ "$code" -lt 128 ] || exit "$code"
      if [ "$code" != 0 ]; then
        if jobs_archive_fallback "$code" "$http_code"; then source_url="$JOBS_ARCHIVE_URL"; continue; fi
        case "$code:$http_code" in
          33:*|*:416) : > "$target_file.part";;
          6:*|7:*|18:*|28:*|35:*|52:*|55:*|56:*|*:408|*:429|*:5[0-9][0-9]) ;;
          *) fail "下载被拒绝或本机条件不满足（curl=$code，HTTP=$http_code）；不使用部分文件。";;
        esac
      fi
    elif command -v wget >/dev/null 2>&1; then
      run_dependency_command "$transfer_log" wget --no-verbose --server-response --continue --timeout=30 --tries=1 -O "$target_file.part" "$source_url" || code=$?
      [ "$code" -lt 128 ] || exit "$code"
      cat "$transfer_log" >> "$LOG_FILE"
      http_code="$(awk '/HTTP\/[0-9.]+ [0-9][0-9][0-9]/{value=$2} END{print value}' "$transfer_log")"
      if [ "$code" != 0 ]; then
        case "$code:$http_code" in
          4:*|*:408|*:429|*:5[0-9][0-9]) ;;
          *) fail "下载被拒绝或本机条件不满足（wget=$code，HTTP=$http_code）；不使用部分文件。";;
        esac
      fi
    else fail '系统缺少curl/wget；请按本系统文档准备基础下载命令。'; fi
    if [ "$code" = 0 ]; then
      actual="$(hash_file "$target_file.part")"
      [ "$actual" = "$expected" ] || fail "SHA256不匹配，停止使用下载文件：$target_file.part"
      mv "$target_file.part" "$target_file" || fail '无法保存已校验归档。'
      return 0
    fi
    case "$source_url" in
      https://github.com/cloudflare/cloudflared/releases/download/*) fail 'Cloudflare 归档下载暂未完成；保留断点和原工具。' 75;;
    esac
    dependency_retry_wait "$delay" "官方归档暂未获取完成"
    [ "$delay" -ge 15 ] || delay=$((delay * 2)); [ "$delay" -le 15 ] || delay=15
  done
}
# 只为缺失工具读取本仓锁定清单并安装到机器环境缓存。
install_cached_tool() {
  local tool="$1" row="${2:-}" version filename expected source_url kind cache archive staging candidate tool_directory version_directory download_directory
  [ -n "$row" ] || row="$(jobs_deploy_tool_lock | awk -F '\t' -v t="$tool" -v o="$PLATFORM_OS" -v a="$PLATFORM_ARCH" '$1==t&&$2==o&&$3==a{print;exit}')"
  [ -n "$row" ] || fail "缺少${tool}的$PLATFORM_OS/${PLATFORM_ARCH}官方锁定包。"
  version="$(printf '%s\n' "$row" | cut -f4)"; filename="$(printf '%s\n' "$row" | cut -f5)"
  expected="$(printf '%s\n' "$row" | cut -f6)"; source_url="$(printf '%s\n' "$row" | cut -f7)"; kind="$(printf '%s\n' "$row" | cut -f8)"
  case "$tool" in go) tool_directory=Go; version_directory="go$version";; fzf) tool_directory=Fzf; version_directory="$version";; cloudflared) tool_directory=Cloudflared; version_directory="$version";; esac
  cache="$PROJECT_ENV_DIR/Tools/$tool_directory/$version_directory/$PLATFORM_LABEL-$PLATFORM_ARCH"
  [ ! -L "$ENV_ROOT" ] && [ ! -L "$PROJECT_ENV_DIR/Tools/$tool_directory" ] && [ ! -L "$PROJECT_ENV_DIR/Tools/$tool_directory/$version_directory" ] && [ ! -L "$cache" ] || fail '工具缓存目录是软链接，拒绝跟随到项目外。'
  [ ! -L "$cache/go" ] && [ ! -L "$cache/go/bin" ] && [ ! -L "$cache/$tool" ] || fail '工具缓存内部存在软链接，需先人工核对。'
  if [ "$tool" = go ]; then candidate="$cache/go/bin/go"; else candidate="$cache/$tool"; fi
  if tool_healthy "$tool" "$candidate"; then
    if [ -z "${DEPENDENCY_RESOLVER:-}" ] || tool_meets_version "$tool" "$candidate" "$version"; then TOOL_RESULT="$candidate"; return 0; fi
  fi
  mkdir -p "$(dirname "$cache")" || fail '工具缓存目录不可写。'
  [ ! -L "$PROJECT_ENV_DIR/Downloads" ] || fail '下载缓存目录是软链接，拒绝跟随。'
  mkdir -p "$PROJECT_ENV_DIR/Downloads" || fail '无法创建机器下载缓存。'
  download_directory="$(mktemp -d "$PROJECT_ENV_DIR/Downloads/$tool-$version-$PLATFORM_LABEL-$PLATFORM_ARCH.XXXXXXXX")" || fail '无法创建独立下载目录。'
  archive="$download_directory/$filename"; staging="$download_directory/Extract"
  download_verified "$source_url" "$archive" "$expected"
  mkdir -p "$staging" || fail '无法创建独立解包目录。'
  case "$kind" in
    tar.gz|tgz) command -v tar >/dev/null 2>&1 || fail '缺少系统tar。'; tar -xzf "$archive" -C "$staging" >> "$LOG_FILE" 2>&1 || fail "解包${tool}失败。";;
    binary) cp "$archive" "$staging/$tool" || fail '无法保存工具。';;
    *) fail "此Shell入口不处理归档类型：$kind";;
  esac
  if [ "$tool" = go ]; then candidate="$staging/go/bin/go"; else candidate="$staging/$tool"; fi
  [ -f "$candidate" ] && [ ! -L "$candidate" ] || fail '归档缺少预期普通可执行文件。'
  chmod u+x "$candidate" || fail '无法赋予本次工具执行位。'
  tool_healthy "$tool" "$candidate" || fail "安装后${tool}健康复检失败。"
  if [ -n "${DEPENDENCY_RESOLVER:-}" ]; then tool_meets_version "$tool" "$candidate" "$version" || fail "安装后${tool}版本不达标。"; fi
  printf '%s\n' "$expected" > "$staging/artifact.sha256"
  hash_file "$candidate" > "$staging/executable.sha256"
  if [ -e "$cache" ]; then mv "$cache" "$RUN_DIR/tool-before-$tool" || fail '无法保留原损坏工具缓存。'; fi
  mv "$staging" "$cache" || fail '工具缓存安装失败。'
  if [ "$tool" = go ]; then TOOL_RESULT="$cache/go/bin/go"; else TOOL_RESULT="$cache/$tool"; fi
  log_message '0;34' "已准备｜$tool $version｜来源 $source_url"
}
# 仅按本轮PID、启动时间与命令快照回收下载/检查子树。
stop_dependency_tree() {
  local pid="$1" identity="$2" child child_identity
  [ "$pid" != "$$" ] || return 0
  [ -n "$identity" ] && [ "$(LC_ALL=C ps -p "$pid" -o lstart= -o command= 2>/dev/null)" = "$identity" ] || return 0
  for child in $(LC_ALL=C ps -axo pid=,ppid= | awk -v parent="$pid" '$2==parent{print $1}'); do
    [ "$(LC_ALL=C ps -p "$pid" -o lstart= -o command= 2>/dev/null)" = "$identity" ] || return 0
    [ "$(LC_ALL=C ps -p "$child" -o ppid= 2>/dev/null | tr -d ' ')" = "$pid" ] || continue
    child_identity="$(LC_ALL=C ps -p "$child" -o lstart= -o command= 2>/dev/null)"
    stop_dependency_tree "$child" "$child_identity"
  done
  [ "$(LC_ALL=C ps -p "$pid" -o lstart= -o command= 2>/dev/null)" = "$identity" ] || return 0
  kill -TERM "$pid" 2>/dev/null || true
  sleep .1
  if [ "$(LC_ALL=C ps -p "$pid" -o lstart= -o command= 2>/dev/null)" = "$identity" ]; then kill -KILL "$pid" 2>/dev/null || true; fi
}
# 工作进程先登记再启动命令，父入口异常退出时独立收回本轮子树。
dependency_command_worker() {
  local owner="$1" owner_identity="$2" output="$3" worker child='' child_started='' result=0
  shift 3
  if [ -n "${ZSH_VERSION:-}" ]; then zmodload zsh/system || return 1; worker="${sysparams[pid]}";
  elif [ -n "${BASHPID:-}" ]; then worker="$BASHPID";
  else worker="$(exec /bin/sh -c 'printf "%s" "$PPID"')"; fi
  [ -n "$worker" ] && [ "$worker" != "$owner" ] || return 2
  [ ! -L "$RUN_DIR/dependency-workers.tsv" ] || return 1
  printf '%s\t%s\n' "$worker" "$(LC_ALL=C ps -p "$worker" -o lstart= -o command= 2>/dev/null)" >> "$RUN_DIR/dependency-workers.tsv" || return 1
  DEPENDENCY_WORKER_PID="$worker"; DEPENDENCY_WORKER_CHILD=''; DEPENDENCY_WORKER_STARTED=''
  dependency_worker_finish() {
    trap - EXIT
    trap '' HUP INT TERM
    local identity
    local owned="${DEPENDENCY_WORKER_CHILD:-}"
    if [ -n "$owned" ] && [ "$(LC_ALL=C ps -p "$owned" -o ppid= 2>/dev/null | tr -d ' ')" = "$DEPENDENCY_WORKER_PID" ] && [ "$(LC_ALL=C ps -p "$owned" -o lstart= 2>/dev/null)" = "$DEPENDENCY_WORKER_STARTED" ]; then
      identity="$(LC_ALL=C ps -p "$owned" -o lstart= -o command= 2>/dev/null)"
      stop_dependency_tree "$owned" "$identity"
    fi
    [ -z "$owned" ] || wait "$owned" 2>/dev/null || true
  }
  trap 'dependency_worker_finish' EXIT
  trap 'exit 129' HUP
  trap 'exit 130' INT
  trap 'exit 143' TERM
  if [ "$output" = - ]; then "$@" &
  else "$@" > "$output" 2>> "$LOG_FILE" & fi
  child=$!
  child_started="$(LC_ALL=C ps -p "$child" -o lstart= 2>/dev/null)"
  DEPENDENCY_WORKER_CHILD="$child"; DEPENDENCY_WORKER_STARTED="$child_started"
  while kill -0 "$child" 2>/dev/null; do
    [ "$(LC_ALL=C ps -p "$owner" -o lstart= -o command= 2>/dev/null)" = "$owner_identity" ] || return 129
    sleep .2
  done
  if wait "$child"; then result=0; else result=$?; fi
  child=''; DEPENDENCY_WORKER_CHILD=''
  return "$result"
}
# 前台仅等待本轮监督子进程，退出清理可即时中断其实际命令。
run_dependency_command() {
  local output="$1" owner_identity worker result=0 own_timer=0
  shift
  # 引导下载和版本探针可能在阶段外独立执行，不能把动画写入解析器的输出管道。
  if [ "$output" != - ] && [ -z "$DEPLOY_STAGE_PID" ]; then
    start_deploy_stage_timer '等待工具与依赖' "$SECONDS"
    own_timer=1
  fi
  if [ -n "$DEPLOY_STAGE_INFO" ] && [ -n "${target_file:-}" ]; then
    printf '下载 %s.part\n' "$target_file" > "$DEPLOY_STAGE_INFO" || :
  fi
  owner_identity="$(LC_ALL=C ps -p "$$" -o lstart= -o command= 2>/dev/null)"
  dependency_command_worker "$$" "$owner_identity" "$output" "$@" &
  worker=$!
  wait "$worker" || result=$?
  if [ "$own_timer" = 1 ]; then
    stop_deploy_stage_timer
  elif [ -n "$DEPLOY_STAGE_INFO" ] && [ -n "${target_file:-}" ]; then
    : > "$DEPLOY_STAGE_INFO"
  fi
  return "$result"
}
# 下载/查询产物封存前，先停止本轮仍存活的短作业。
cleanup_dependency_commands() {
  local pid identity
  [ -n "${RUN_DIR:-}" ] && [ -f "$RUN_DIR/dependency-workers.tsv" ] && [ ! -L "$RUN_DIR/dependency-workers.tsv" ] || return 0
  while IFS=$'\t' read -r pid identity; do
    case "$pid" in ''|*[!0-9]*) continue;; esac
    stop_dependency_tree "$pid" "$identity"
  done < "$RUN_DIR/dependency-workers.tsv"
}
# 只给可重试的网络获取等待退避，校验与参数错误直接停止。
dependency_retry_wait() {
  local seconds="$1" reason="$2"
  log_message '1;33' "$reason；${seconds}秒后继续获取，Ctrl+C可取消。"
  run_dependency_command "$RUN_DIR/dependency-wait.out" sleep "$seconds" || exit "$?"
}
# 用本轮私有副本查询和构建，源工程的模块锁始终不写入。
prepare_module_copy() {
  local source="$1" name="$2" directory="$RUN_DIR/module-manifests/$2"
  [ -f "$source/go.mod" ] || fail "缺少模块清单：$source/go.mod"
  mkdir -p "$directory" || fail '无法创建本轮模块清单目录。'
  cp "$source/go.mod" "$directory/module.mod" || fail '无法复制模块清单。'
  if [ -f "$source/go.sum" ]; then cp "$source/go.sum" "$directory/module.sum" || fail '无法复制模块校验锁。'; fi
  MODULE_MODFILE="$directory/module.mod"
}
# 解析器只依赖标准库，由菜单引导阶段已准备的健康Go构建。
prepare_dependency_resolver() {
  jobs_deploy_sources "$RUN_DIR" || fail '无法准备内嵌部署源码。'
  local source="$RUN_DIR/resolver-src"
  prepare_module_copy "$source" resolver
  DEPENDENCY_RESOLVER="$RUN_DIR/dependency-versions"
  log_message '0;34' '依赖检查｜准备本轮官方稳定版本解析器；不会修改源码或全局工具。'
  (cd "$source" && GOROOT= GOWORK=off GOTOOLCHAIN=local GOTELEMETRY=off run_dependency_command "$RUN_DIR/dependency-build.out" "$GO_EXECUTABLE" build -mod=readonly -buildvcs=false -modfile="$MODULE_MODFILE" -o "$DEPENDENCY_RESOLVER" .) >> "$LOG_FILE" 2>&1 || fail '版本解析器构建失败，停止部署。'
}
# 读取实际稳定版号，拒绝把开发版或预发布输出当作稳定工具。
tool_version() {
  local tool="$1" candidate="$2" info
  case "$tool" in
    go) info="$(GOROOT= GOTOOLCHAIN=local "$candidate" version 2>/dev/null)" || return 1; printf '%s\n' "$info" | sed -nE 's/^go version go([0-9]+\.[0-9]+(\.[0-9]+)?)([[:space:]].*)?$/\1/p';;
    fzf) info="$(FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$candidate" --version 2>/dev/null)" || return 1; printf '%s\n' "$info" | sed -nE 's/^([0-9]+\.[0-9]+(\.[0-9]+)?)([[:space:]].*)?$/\1/p';;
    cloudflared) info="$("$candidate" --version 2>/dev/null)" || return 1; printf '%s\n' "$info" | sed -nE 's/^cloudflared version ([0-9]+\.[0-9]+(\.[0-9]+)?)([[:space:]].*)?$/\1/p';;
    *) return 1;;
  esac
}
# 比较器用退出码区分旧版本与非法输入，不把旧版当解析器故障。
tool_at_least() {
  local installed="$1" target="$2" result code
  if result="$("$DEPENDENCY_RESOLVER" --compare "$installed" --at-least "$target" 2>> "$LOG_FILE")"; then
    [ "$result" = 1 ] || fail '版本比较器返回异常。'
    return 0
  else
    code=$?
    if [ "$code" = 1 ] && [ "$result" = 0 ]; then return 1; fi
    fail '无法可靠比较工具版本，停止部署。'
  fi
}
# 只有当前功能与实际稳定版本同时达标，候选工具才可复用。
tool_meets_version() {
  local tool="$1" candidate="$2" target="$3" version
  tool_healthy "$tool" "$candidate" || return 1
  case "$candidate" in "$PROJECT_ENV_DIR"/Tools/*)
    local cache_root="${candidate%/*}"
    [ "$tool" != go ] || cache_root="${candidate%/go/bin/go}"
    [ -f "$cache_root/executable.sha256" ] && [ "$(cat "$cache_root/executable.sha256")" = "$(hash_file "$candidate")" ] || return 1;;
  esac
  version="$(tool_version "$tool" "$candidate")" || return 1
  [ -n "$version" ] && tool_at_least "$version" "$target"
}
# 每次正常部署重新查官方稳定发行版，只有临时网络失败持续重试。
resolve_latest_asset() {
  local tool="$1" row code delay=1 expected_url
  local -a arguments
  arguments=(--tool "$tool" --os "$PLATFORM_OS" --arch "$PLATFORM_ARCH" --locked-manifest "$RUN_DIR/bootstrap.tsv")
  [ "$tool" != go ] || arguments+=(--minimum-go 1.26.0)
  while :; do
    if run_dependency_command "$RUN_DIR/dependency-latest-$tool.tsv" "$DEPENDENCY_RESOLVER" "${arguments[@]}"; then row="$(cat "$RUN_DIR/dependency-latest-$tool.tsv")"; break; else code=$?; fi
    [ "$code" -lt 128 ] || exit "$code"
    [ "$code" = 75 ] || fail "官方${tool}版本或摘要无法确认，停止部署；详见日志。"
    [ "$tool" != cloudflared ] || fail "Cloudflare 稳定版本查询暂未完成；本轮保留本机入口。" 75
    dependency_retry_wait "$delay" "官方${tool}版本查询暂未完成"
    [ "$delay" -ge 15 ] || delay=$((delay * 2)); [ "$delay" -le 15 ] || delay=15
  done
  [ "$(printf '%s\n' "$row" | awk -F '\t' 'NF==8{n++} END{print n+0}')" = 1 ] && [ "$(printf '%s\n' "$row" | wc -l | tr -d ' ')" = 1 ] || fail '官方版本解析行格式不完整。'
  IFS=$'\t' read -r RESOLVED_TOOL RESOLVED_OS RESOLVED_ARCH RESOLVED_VERSION RESOLVED_FILENAME RESOLVED_SHA RESOLVED_URL RESOLVED_KIND <<RESOLVED_ASSET
$row
RESOLVED_ASSET
  [ "$RESOLVED_TOOL/$RESOLVED_OS/$RESOLVED_ARCH" = "$tool/$PLATFORM_OS/$PLATFORM_ARCH" ] || fail '官方版本平台或架构与本机不符。'
  printf '%s\n' "$RESOLVED_VERSION" | grep -Eq '^[0-9]+\.[0-9]+(\.[0-9]+)?$' || fail '官方版本不是稳定数字版本。'
  if [ "$RESOLVED_KIND" = unsupported ]; then
    [ "$RESOLVED_FILENAME/$RESOLVED_SHA/$RESOLVED_URL" = '-/-/-' ] || fail '不支持的平台资产返回格式异常。'
  else
    case "$RESOLVED_KIND" in tar.gz|tgz|binary) ;; *) fail '官方资产归档类型与本Shell平台不符。';; esac
    printf '%s\n' "$RESOLVED_SHA" | grep -Eq '^[a-fA-F0-9]{64}$' || fail '官方资产缺少可信SHA256。'
    case "$RESOLVED_FILENAME" in ''|*/*|*\\*|*:*|.|..) fail '官方资产文件名无效。';; esac
    case "$tool" in go) expected_url="https://go.dev/dl/$RESOLVED_FILENAME";; fzf) expected_url="https://github.com/junegunn/fzf/releases/download/v$RESOLVED_VERSION/$RESOLVED_FILENAME";; cloudflared) expected_url="https://github.com/cloudflare/cloudflared/releases/download/$RESOLVED_VERSION/$RESOLVED_FILENAME";; esac
    [ "$RESOLVED_URL" = "$expected_url" ] || fail '官方资产来源与稳定版本不匹配。'
  fi
  RESOLVED_ROW="$row"
}
# 仍能满足项目要求的旧工具可以沿用；非交互或 EOF 不授权升级。
offer_tool_upgrade() {
  local answer
  [ -t 0 ] && [ -t 2 ] || return 1
  jobs_prompt_output printf '%s' '直接回车跳过更新并继续；输入任意字符后回车执行升级：' >&2
  IFS= read -r answer && [ -n "$answer" ]
}

# 然后按显式路径、系统工具和版本缓存的实际健康及版本选取工具。
resolve_latest_tool() {
  local tool="$1" explicit='' initial='' candidate version current_version best='' best_version='' directory relative target row kind minimum fallback='' fallback_version=''
  resolve_latest_asset "$tool" || return $?
  target="$RESOLVED_VERSION"; row="$RESOLVED_ROW"; kind="$RESOLVED_KIND"; minimum="$target"
  case "$tool" in
    go) explicit="${GO_BIN:-}"; initial="${GO_EXECUTABLE:-}"; directory=Go; relative=go/bin/go;;
    fzf) explicit="${WB_FZF_BIN:-}"; initial="${FZF_EXECUTABLE:-}"; directory=Fzf; relative=fzf;;
    cloudflared) explicit="${WB_CLOUDFLARED_BIN:-}"; initial="${CLOUDFLARED_EXECUTABLE:-}"; directory=Cloudflared; relative=cloudflared;;
  esac
  [ -n "$initial" ] || initial="$(command -v "$tool" 2>/dev/null || true)"
  if [ -n "$explicit" ]; then
    case "$explicit" in /*) ;; *) explicit="$PROJECT_DIR/$explicit";; esac
    initial="$explicit"
  fi
  current_version="$(tool_version "$tool" "$initial" 2>/dev/null || true)"
  log_message '0;34' "工具版本｜$tool｜当前 ${current_version:-未安装或不可识别}｜官方稳定目标 $target"
  if [ -n "$explicit" ]; then
    if tool_meets_version "$tool" "$explicit" "$target"; then
      best="$explicit"
    elif [ "$kind" != unsupported ] && tool_meets_version "$tool" "$explicit" 0.0.0; then
      fallback="$explicit"
      fallback_version="$current_version"
    elif [ "$tool" != cloudflared ] || [ "$kind" = unsupported ]; then
      fail "显式${tool}不满足本项目最低版本或功能要求；请核对配置，原文件保留。"
    else
      log_message '1;33' "显式 cloudflared 未通过功能检查，保留原文件并尝试受管版本｜$explicit"
      explicit=''
    fi
  fi
  if [ -z "$best" ]; then
    [ "$kind" != unsupported ] || fail "官方${tool} $target未提供$PLATFORM_OS/$PLATFORM_ARCH成品；仅可显式指定匹配的原生新版工具。"
    for candidate in "$initial" "$(command -v "$tool" 2>/dev/null || true)" "$ENV_ROOT/$directory"/*/"$PLATFORM_LABEL-$PLATFORM_ARCH/$relative" "$PROJECT_ENV_DIR/Tools/$directory"/*/"$PLATFORM_LABEL-$PLATFORM_ARCH/$relative"; do
      tool_meets_version "$tool" "$candidate" 0.0.0 || continue
      version="$(tool_version "$tool" "$candidate")" || continue
      if tool_at_least "$version" "$target"; then
        if [ -z "$best" ] || tool_at_least "$version" "$best_version"; then best="$candidate"; best_version="$version"; fi
      elif [ -z "$fallback" ] || { [ -z "$explicit" ] && tool_at_least "$version" "$fallback_version"; }; then
        fallback="$candidate"; fallback_version="$version"
      fi
    done
    if [ -n "$fallback" ] && { [ -z "$best" ] || [ "$fallback" = "$explicit" ]; }; then
      log_message '1;33' "当前 $tool $fallback_version 可用；官方稳定版 $target 可选更新。"
      if ! offer_tool_upgrade; then
        best="$fallback"
        minimum=0.0.0
        log_message '0;34' "已跳过 $tool 更新，继续使用：$fallback"
      fi
    fi
    if [ -z "$best" ]; then install_cached_tool "$tool" "$row"; best="$TOOL_RESULT"; fi
    tool_meets_version "$tool" "$best" "$minimum" || fail "${tool}采用版本未通过复检，停止部署。"
  fi
  version="$(tool_version "$tool" "$best")"
  log_message '0;34' "采用工具｜$tool $version｜$best"
  case "$tool" in go) GO_EXECUTABLE="$best";; fzf) FZF_EXECUTABLE="$best";; cloudflared) CLOUDFLARED_EXECUTABLE="$best";; esac
}
# 版本选择可能等待操作者输入，期间不启动阶段计时输出。
prepare_latest_tools() {
  log_message '1;36' '开始｜核对与准备 Go 和 fzf'
  resolve_latest_tool go || return $?
  resolve_latest_tool fzf || return $?
  log_message '1;32' '完成｜Go 和 fzf 已通过版本与能力复检。'
}
# 报告阶段只读核对当前模块路径，不发现换路径的新主版本。
check_module_updates() {
  local name="$1" source="$2" code output="$RUN_DIR/module-updates-$1.txt" seconds="${WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS:-30}"
  case "$seconds" in ''|*[!0-9]*) fail 'WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS须为1..300秒。';; esac
  [ "$seconds" -ge 1 ] && [ "$seconds" -le 300 ] || fail '业务依赖检查超时须为1..300秒。'
  prepare_module_copy "$source" "$name-check"
  log_message '0;34' "业务依赖检查｜$name｜最多${seconds}秒，仅检查当前模块路径；源码依赖锁保持不变。"
  if (configure_go_module_source && GOROOT= run_dependency_command "$output" "$DEPENDENCY_RESOLVER" --module-report --go-bin "$GO_EXECUTABLE" --module-dir "$source" --modfile "$MODULE_MODFILE" --timeout-seconds "$seconds"); then
    if [ -s "$output" ]; then
      log_message '1;33' "业务库可更新｜$name｜候选版本："
      awk -F '\t' 'NF==3{printf "%s %s -> %s\n",$1,$2,$3}' "$output" | deploy_stage_output
    else log_message '0;34' "业务依赖检查完成｜$name当前模块路径未报告更新；未检查换路径的新主版本。"; fi
  else
    code=$?
    [ "$code" = 3 ] || fail "业务依赖检查的参数、路径或源码锁校验失败（$name，退出码$code）；停止核对。" "$code"
    rm -f -- "$output" || return 1
    log_message '1;33' "业务依赖检查未完成或超时｜$name｜按现有锁构建，不视为已确认最新；详见日志。"
  fi
}
# 后端和二维码各自独立检查，客户端工具链不在本部署中暗中升级。
check_business_dependencies() {
  check_module_updates backend "$PROJECT_DIR/项目代码/服务端代码/后端代码"
  check_module_updates qr "$RUN_DIR/qr-src"
}

# 升级确认在体检结束后独立等待输入，跳过则按现有锁文件构建。
offer_backend_dependency_update() {
  local source="$PROJECT_DIR/项目代码/服务端代码/后端代码" report="$RUN_DIR/module-updates-backend.txt"
  local answer result=0
  [ ! -e "$source/.repair-workbench-module-update" ] && [ ! -L "$source/.repair-workbench-module-update" ] ||
    fail '源码依赖锁发布尚未结束或留有恢复材料，停止构建；请先核对报告。'
  [ -s "$report" ] && [ -t 0 ] && [ -t 1 ] || return 0
  log_message '0;34' '后端更新通过回归后会写入源码 go.mod 和 go.sum，应用于后续部署。'
  jobs_prompt_output printf '%s' '直接回车更新后端依赖，输入任意字符后回车跳过：'
  if ! IFS= read -r answer || [ -n "$answer" ]; then
    log_message '0;34' '已跳过后端依赖更新。'
    return 0
  fi
  start_deploy_stage_timer '更新后端依赖与回归' "$SECONDS"
  (
    set -o pipefail
    configure_go_module_source
    GOROOT= run_dependency_command - "$DEPENDENCY_RESOLVER" --upgrade-module-report \
      --go-bin "$GO_EXECUTABLE" --module-dir "$source" \
      --modfile "$RUN_DIR/module-manifests/backend-check/module.mod" --update-report "$report" \
      --external-tests "$PROJECT_DIR/.测试/后端/单元" 2>&1 | deploy_stage_output
  ) || result=$?
  stop_deploy_stage_timer
  [ "$result" -lt 128 ] || return "$result"
  [ ! -e "$source/.repair-workbench-module-update" ] && [ ! -L "$source/.repair-workbench-module-update" ] ||
    fail '源码依赖锁发布尚未结束或留有恢复材料，停止构建；请先核对报告。'
  if [ "$result" != 0 ]; then
    log_message '1;33' "后端依赖更新或回归未通过（退出码 $result），按现有源码锁构建。诊断：$LOG_FILE"
  fi
}

# 对实际调用的工具执行最小版本和必要参数健康检查。
tool_healthy() {
  local tool="$1" candidate="$2" info minor
  [ -n "$candidate" ] && [ -x "$candidate" ] || return 1
  case "$tool" in
    go) info="$(GOROOT= GOTOOLCHAIN=local GOTELEMETRY=off "$candidate" version 2>/dev/null)" || return 1; minor="$(printf '%s\n' "$info" | sed -n 's/.*go1\.\([0-9][0-9]*\).*/\1/p')"; [ -n "$minor" ] && [ "$minor" -ge 26 ];;
    fzf) FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$candidate" --version >/dev/null 2>&1 && FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$candidate" --help 2>/dev/null | grep -- '--expect' >/dev/null;;
    cloudflared)
      "$candidate" --version >/dev/null 2>&1 || return 1
      info="$("$candidate" tunnel --help 2>/dev/null)" || return 1
      printf '%s\n' "$info" | grep -- '--url' >/dev/null && printf '%s\n' "$info" | grep -- '--config' >/dev/null && printf '%s\n' "$info" | grep -- '--no-autoupdate' >/dev/null &&
        printf '%s\n' "$info" | grep -- '--origin-ca-pool' >/dev/null && printf '%s\n' "$info" | grep -- '--origin-server-name' >/dev/null;;
    *) return 1;;
  esac
}
# 选择模式前只读复用健康fzf；缺失时放本次会话，不改旧部署清单。
prepare_fzf() {
  local candidate="${WB_FZF_BIN:-$(command -v fzf 2>/dev/null || true)}" previous_env="$PROJECT_ENV_DIR" project_id
  if tool_healthy fzf "$candidate"; then FZF_EXECUTABLE="$candidate"; return 0; fi
  project_id="$(printf '%s' "$PROJECT_DIR" | cksum | awk '{print $1}')"
  for candidate in "$ENV_ROOT/Projects/RepairWorkbench/$project_id"/Tools/Fzf/*/"$PLATFORM_LABEL-$PLATFORM_ARCH"/fzf \
                   "$ENV_ROOT/Projects/RepairWorkbench/$project_id-lan"/Tools/Fzf/*/"$PLATFORM_LABEL-$PLATFORM_ARCH"/fzf; do
    if tool_healthy fzf "$candidate"; then FZF_EXECUTABLE="$candidate"; return 0; fi
  done
  PROJECT_ENV_DIR="$RUN_DIR/bootstrap-environment"
  install_cached_tool fzf
  FZF_EXECUTABLE="$TOOL_RESULT"
  PROJECT_ENV_DIR="$previous_env"
}
# 本地默认回环，扩大访问范围时明确选择；取消保留旧实例。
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

select_deploy_mode() {
  local selected code scope page="${1:-mode}"
  while :; do
    if [ "$page" = mode ]; then
      selected="$(printf '%s\n' $'local\t调试模式' $'server\t线上模式' | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$FZF_EXECUTABLE" --no-multi --no-sort --delimiter='\t' --with-nth=2 --layout=reverse --border --prompt='部署模式 > ' --header='↑/↓选择、回车确认；Esc取消。')"
      code=$?
      case "$code" in 0) ;; 1|130) exit 0;; *) fail "fzf选择器异常退出：$code。" "$code";; esac
      case "$selected" in
        $'server\t线上模式') DEPLOY_MODE=server; return 0;;
        $'local\t调试模式') ;;
        '') exit 0;;
        *) fail '选择结果异常。';;
      esac
    fi
    page=mode

    scope="$(printf '%s\n' $'tunnel\tWeb 调试（Tunnel，直接使用可信 HTTPS）' $'private\t仅本机／模拟器' $'lan\t局域网真机联调（同一 Wi-Fi，无穿透）' | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$FZF_EXECUTABLE" --no-multi --no-sort --delimiter='\t' --with-nth=2 --layout=reverse --border --expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-alt-left,ctrl-shift-left,ctrl-alt-shift-left --bind='up:up,down:down,esc:abort,ctrl-c:abort' --prompt='调试模式 > ' --header='浏览器免导入项目 CA 请选 Tunnel；本机／同网入口可单独使用。← 回到上一页配置；Esc取消。')"
    code=$?
    case "${scope%%$'\n'*}" in
      left|*-left) jobs_config_drain_input || return $?; continue ;;
    esac
    case "$code" in 0) ;; 1|130) exit 0;; *) fail "fzf本地访问选择异常：$code。" "$code";; esac
    case "$scope" in
      $'\nprivate\t'*) DEPLOY_MODE=private; return 0;;
      $'\nlan\t'*) DEPLOY_MODE=lan; return 0;;
      $'\ntunnel\t'*) DEPLOY_MODE=local; return 0;;
      '') exit 0;;
      *) fail '本地访问选择异常。';;
    esac
  done
}
# 局域网或源码搬迁后的本地调试使用独立运行目录与 PostgreSQL。
configure_lan_runtime() {
  case "$DEPLOY_MODE" in private|lan|local) ;; *) return 0;; esac
  case "$DEPLOY_MODE:$PLATFORM_LABEL" in
    private:MacOS|lan:MacOS)
      local profile_status=0
      repair_select_migrated_postgres_profile || profile_status=$?
      case "$profile_status" in
        0)
          ISOLATED_DEBUG_RUNTIME=1
          unset WB_DATA_DIR WB_KEY_FILE WB_TIDB_DSN WB_REQUIRE_DB_TLS WB_BACKUP_DIR
          return 0;;
        1) ;;
        *) fail '迁移的 PostgreSQL 本机资料登记异常，请核对登记文件。';;
      esac
      ;;
  esac
  local settings="$RUNTIME_ROOT/deploy-state/settings.tsv" recorded_project
  if [ "$DEPLOY_MODE" != lan ]; then
    [ -z "${WB_RUNTIME_DIR:-}" ] && [ -f "$settings" ] && [ ! -L "$settings" ] && [ -O "$settings" ] || return 0
    recorded_project="$(awk -F '\t' '$1=="project_root"{print $2;exit}' "$settings")"
    [ -n "$recorded_project" ] && [ "$recorded_project" != "$PROJECT_DIR" ] || return 0
    log_message '0;34' '默认运行资料登记在另一项目路径，本地调试使用独立合成资料。'
  fi
  ISOLATED_DEBUG_RUNTIME=1
  if [ -z "${WB_RUNTIME_DIR:-}" ]; then
    local project_id
    project_id="$(printf '%s' "$PROJECT_DIR" | cksum | awk '{print $1}')"
    RUNTIME_ROOT="$RUNTIME_ROOT-LAN-$project_id"
  fi
  unset WB_DATA_DIR WB_KEY_FILE WB_TIDB_DSN WB_REQUIRE_DB_TLS WB_BACKUP_DIR
}
# 本地独立运行目录的缓存也独立登记，反部署可按同样的规则定位。
deploy_project_cache() {
  local project_id runtime_id
  project_id="$(printf '%s' "$PROJECT_DIR" | cksum | awk '{print $1}')"
  if [ "$MIGRATED_POSTGRES_PROFILE" = 1 ]; then
    project_id="$project_id-pg19"
  elif [ "$ISOLATED_DEBUG_RUNTIME" = 1 ]; then
    project_id="$project_id-lan"
    if [ -n "${WB_RUNTIME_DIR:-}" ]; then
      runtime_id="$(printf '%s' "$RUNTIME_ROOT" | cksum | awk '{print $1}')"
      project_id="$project_id-$runtime_id"
    fi
  fi
  printf '%s/Projects/RepairWorkbench/%s\n' "$ENV_ROOT" "$project_id"
}
# 根据本机 Wi-Fi 接口取实际 IPv4，先展示范围，再停止旧会话。
configure_lan_access() {
  [ "$DEPLOY_MODE" = lan ] || return 0
  local interface ip port
  interface="$(LC_ALL=C /usr/sbin/networksetup -listallhardwareports | awk '/^Hardware Port: (Wi-Fi|AirPort)$/ {getline; if ($1 == "Device:") print $2; exit}')" || fail '无法识别 Mac 的 Wi-Fi 接口。'
  [ -n "$interface" ] || fail '未找到 Wi-Fi 接口；请连接可信 Wi-Fi 后重试。'
  ip="$(/usr/sbin/ipconfig getifaddr "$interface")" || fail 'Wi-Fi 当前没有 IPv4；请先让 Mac 和手机接入同一网络。'
  if ! printf '%s\n' "$ip" | awk -F. 'NF == 4 {for (i=1; i<=4; i++) if ($i !~ /^[0-9]+$/ || $i > 255) exit 1; valid = ($1 == 10 || ($1 == 172 && $2 >= 16 && $2 <= 31) || ($1 == 192 && $2 == 168))} END {exit !valid}'; then
    fail 'Wi-Fi 没有可用的私有 IPv4；本轮保持服务现场，请检查网络。'
  fi
  port="$(workbench_port)" || fail '监听端口须在1..65535。'
  LAN_ADDR="$ip:$port"
  LAN_URL="https://$LAN_ADDR"
  log_message '1;36' "同一 Wi-Fi 真机联调｜${interface}｜${LAN_URL}｜仅使用合成测试资料，无穿透。"
  log_message '0;34' "本轮合成资料目录｜$RUNTIME_ROOT"
  local input_status=0
  jobs_config_read '已了解局域网访问范围，按回车继续；其它输入取消：' || input_status=$?
  case "$input_status" in
    0) [ -z "$JOBS_CONFIG_ANSWER" ] || exit 0 ;;
    10) return 10 ;;
    130) exit 0 ;;
    *) return "$input_status" ;;
  esac
}
# 本地模式只需回车确认公开范围，取消时保留原运行实例。
configure_tunnel_access() {
  [ "$DEPLOY_MODE" = local ] || return 0
  log_message '0;34' '将公开前台和管理后台的演示入口：任何取得链接的人均可访问；只使用合成数据。'
  local confirmation
  jobs_config_read '已了解公开演示范围，按回车继续；其它输入取消：' || return $?
  [ -z "$JOBS_CONFIG_ANSWER" ] || exit 0
}
# 发现可用Go，显式配置错误时不擅自更换到其它版本。
prepare_go() {
  local candidate=""
  if [ -n "${GO_BIN:-}" ]; then
    candidate="$GO_BIN"; case "$candidate" in /*) ;; *) candidate="$PROJECT_DIR/$candidate";; esac
    tool_healthy go "$candidate" || fail 'GO_BIN指定工具不可用或低于Go1.26。'
    GO_EXECUTABLE="$candidate"; return 0
  fi
  candidate="$(command -v go 2>/dev/null || true)"
  if tool_healthy go "$candidate"; then GO_EXECUTABLE="$candidate"; return 0; fi
  for candidate in "$ENV_ROOT"/Go/go*/"$PLATFORM_LABEL-$PLATFORM_ARCH"/go/bin/go; do
    if tool_healthy go "$candidate"; then GO_EXECUTABLE="$candidate"; return 0; fi
  done
  install_cached_tool go; GO_EXECUTABLE="$TOOL_RESULT"
}
# 核对官方稳定版，隔离可选 Tunnel 工具的失败与本机服务。
find_healthy_tunnel_tool() {
  local candidate version best='' best_version='' explicit="${WB_CLOUDFLARED_BIN:-}"
  case "$explicit" in ''|/*) ;; *) explicit="$PROJECT_DIR/$explicit";; esac
  for candidate in "$explicit" "${CLOUDFLARED_EXECUTABLE:-}" "$(command -v cloudflared 2>/dev/null || true)" \
      "$ENV_ROOT/Cloudflared"/*/"$PLATFORM_LABEL-$PLATFORM_ARCH/cloudflared" \
      "$PROJECT_ENV_DIR/Tools/Cloudflared"/*/"$PLATFORM_LABEL-$PLATFORM_ARCH/cloudflared"; do
    tool_meets_version cloudflared "$candidate" 0.0.0 || continue
    version="$(tool_version cloudflared "$candidate")"
    if [ -z "$best" ] || tool_at_least "$version" "$best_version"; then
      best="$candidate"
      best_version="$version"
    fi
  done
  [ -n "$best" ] || return 1
  printf '%s\n' "$best"
}

prepare_tunnel_tool() {
  local candidate code=0 tool_path="$RUN_DIR/cloudflared-selected"
  (
    trap - EXIT
    resolve_latest_tool cloudflared >&2 || exit $?
    printf '%s\n' "$CLOUDFLARED_EXECUTABLE" > "$tool_path"
  ) || code=$?
  [ "$code" -lt 128 ] || return "$code"
  if [ "$code" = 0 ] && IFS= read -r candidate < "$tool_path" &&
     tool_meets_version cloudflared "$candidate" 0.0.0; then
    CLOUDFLARED_EXECUTABLE="$candidate"
    return 0
  fi
  CLOUDFLARED_EXECUTABLE="$(find_healthy_tunnel_tool)" || return 1
  log_message '1;33' "cloudflared 更新未完成，继续使用通过回源能力检查的版本：$CLOUDFLARED_EXECUTABLE"
}
# Web 回环和局域网 HTTPS 共享服务端口，但分别绑定各自地址。
workbench_port() {
  local address="${WB_ADDR:-127.0.0.1:8098}" port
  port="${address##*:}"
  case "$port" in ''|*[!0-9]*) return 1;; esac
  [ "$port" -gt 0 ] && [ "$port" -le 65535 ] || return 1
  printf '%s\n' "$port"
}
# 正常部署只读专用 PostgreSQL 连接配置文件。独立联调不继承外部实例。
configure_postgres_storage() {
  local config="${WB_POSTGRES_DSN_FILE:-$RUNTIME_ROOT/postgres.dsn}"
  if [ "${ISOLATED_DEBUG_RUNTIME:-0}" = 1 ]; then config="$RUNTIME_ROOT/postgres.dsn"; fi
  [ -z "${WB_TIDB_DSN:-}" ] || fail '当前仍配置 TiDB，请按 PostgreSQL 迁移说明准备独立运行目录。'
  case "$config" in /*) ;; *) fail 'WB_POSTGRES_DSN_FILE 须为绝对文件路径。';; esac
  [ -f "$config" ] && [ ! -L "$config" ] && [ -O "$config" ] &&
    [ "$(deploy_state_path "$config")" = "$config" ] || fail '请在当前运行目录准备私有 PostgreSQL 19 连接配置 postgres.dsn。'
  local permission
  if [ "$EXPECTED_OS" = darwin ]; then
    permission="$(stat -f '%Lp' "$config")"
  else
    permission="$(stat -c '%a' -- "$config")"
  fi
  case "$permission" in 400|600) ;; *) fail 'PostgreSQL 连接配置须仅当前用户可读，权限应为 0600 或 0400。';; esac
  export WB_STORAGE_MODE=postgres WB_POSTGRES_DSN_FILE="$config"
}
# 解析项目本地路径并保留原有数据、密钥和回环监听语义。
configure_paths() {
  export WB_ADDR="${WB_ADDR:-127.0.0.1:8098}"
  case "$WB_ADDR" in 127.0.0.1:*|localhost:*|'[::1]':*) ;; *) fail 'WB_ADDR只允许本机回环地址。';; esac
  workbench_port >/dev/null || fail '监听端口须在1..65535。'
  unset WB_LOCAL_TLS_CERT WB_LOCAL_TLS_KEY WB_LAN_ADDR WB_LAN_TLS_CERT WB_LAN_TLS_KEY
  export WB_PROJECT_ROOT="$PROJECT_DIR" WB_RUNTIME_DIR="$RUNTIME_ROOT"
  export WB_DATA_DIR="${WB_DATA_DIR:-$RUNTIME_ROOT/data}"
  export WB_WEB_DIR="${WB_WEB_DIR:-$PROJECT_DIR/项目代码/大前端代码/PC／Web端代码/Web/维修工作台}"
  export WB_ADMIN_DIR="${WB_ADMIN_DIR:-$PROJECT_DIR/项目代码/大前端代码/后台管理端/Web}"
  export WB_ADMIN_FLUTTER_DIR="${WB_ADMIN_FLUTTER_DIR:-$PROJECT_DIR/项目代码/大前端代码/后台管理端/Flutter/Dist/Web}"
  export WB_CLIENT_FLUTTER_DIR="${WB_CLIENT_FLUTTER_DIR:-$PROJECT_DIR/项目代码/大前端代码/移动端代码/Flutter/Dist/Web}"
  export WB_ADMIN_CONTRACT_DIR="${WB_ADMIN_CONTRACT_DIR:-$PROJECT_DIR/项目代码/大前端代码/后台管理端/共享契约}"
  local name value
  for name in WB_DATA_DIR WB_WEB_DIR WB_ADMIN_DIR WB_ADMIN_FLUTTER_DIR WB_CLIENT_FLUTTER_DIR WB_ADMIN_CONTRACT_DIR WB_KEY_FILE WB_BACKUP_DIR; do
    eval 'value=${'"$name"'-}'
    if [ -n "$value" ]; then case "$value" in /*) ;; *) value="$PROJECT_DIR/$value";; esac; export "$name=$value"; fi
  done
  [ -f "$WB_WEB_DIR/index.html" ] || fail '缺少工作台页面。'
  WORKBENCH_BINARY="$RUNTIME_ROOT/workbench"
  local go_cache="$PROJECT_ENV_DIR/GoCache/$PLATFORM_LABEL-$PLATFORM_ARCH"
  for name in Build Modules Path; do [ ! -L "$go_cache/$name" ] || fail "缓存${name}是软链接，拒绝跟随。"; done
  export GOCACHE="$go_cache/Build" GOMODCACHE="$go_cache/Modules" GOPATH="$go_cache/Path" GOTOOLCHAIN=local GOTELEMETRY=off
}
# 本地调试使用 HTTPS，服务器模式保留由部署方代理的 HTTP 回环。
loopback_url() {
  case "$DEPLOY_MODE" in
    private|lan|local) printf 'https://%s' "$WB_ADDR";;
    *) printf 'http://%s' "$WB_ADDR";;
  esac
}
# 本地入口复用调试 CA，每次签发当前回环及可选 Wi-Fi 地址的叶证书。
prepare_local_tls() {
  [ "$DEPLOY_MODE" != server ] || return 0
  local directory="$RUN_DIR/lan-tls" ca_directory="$RUNTIME_ROOT/local-https-ca"
  deploy_state_track tree "$ca_directory"
  "$WORKBENCH_BINARY" -prepare-lan-tls "$directory" -local-ca-dir "$ca_directory" -lan-ip "${LAN_ADDR%:*}" >> "$LOG_FILE" 2>&1 ||
    fail "本机 HTTPS 证书准备失败。日志：$LOG_FILE"
  deploy_state_seal "$ca_directory" || fail '无法核对本机调试 CA 文件。'
  export WB_LOCAL_TLS_CERT="$directory/server.pem" WB_LOCAL_TLS_KEY="$directory/server.key"
  if [ -n "$LAN_ADDR" ]; then
    export WB_LAN_ADDR="$LAN_ADDR" WB_LAN_TLS_CERT="$WB_LOCAL_TLS_CERT" WB_LAN_TLS_KEY="$WB_LOCAL_TLS_KEY"
  fi
}
# 只移除本轮证书目录中的临时私钥，公开证书可留作核对。
cleanup_lan_private_keys() {
  [ -n "$RUN_DIR" ] && [ -d "$RUN_DIR/lan-tls" ] && [ ! -L "$RUN_DIR/lan-tls" ] || return 0
  /bin/rm -f -- "$RUN_DIR/lan-tls/root-ca.key" "$RUN_DIR/lan-tls/server.key"
}
# 只为未配置下载源的构建子进程设置回退，不覆盖用户或私库策略。
configure_go_module_source() {
  local effective_proxy go_env_file
  effective_proxy="$("$GO_EXECUTABLE" env GOPROXY)" || fail '无法读取Go模块下载源。'
  go_env_file="$("$GO_EXECUTABLE" env GOENV)" || fail '无法读取Go环境配置位置。'
  if [ "${GOPROXY+x}" = x ]; then
    log_message '0;34' '依赖来源｜沿用进程显式GOPROXY（含空值／off），不追加公共镜像。'
  elif [ "$go_env_file" != off ] && [ -f "$go_env_file" ] && grep -q '^GOPROXY=' "$go_env_file"; then
    log_message '0;34' '依赖来源｜沿用Go用户配置GOPROXY，不追加公共镜像。'
  elif [ "$effective_proxy" = 'https://proxy.golang.org,direct' ]; then
    jobs_package_source https://proxy.golang.org https://goproxy.cn 'golang.org/x/text/@v/list' || return $?
    case "$JOBS_PACKAGE_SOURCE" in
      https://goproxy.cn) export GOPROXY='https://goproxy.cn|https://proxy.golang.org|direct' ;;
      https://proxy.golang.org) export GOPROXY='https://proxy.golang.org|direct' ;;
    esac
  else
    log_message '0;34' '依赖来源｜沿用Go现有下载策略，不追加公共镜像。'
  fi
  log_message '0;34' "依赖缓存｜$GOMODCACHE；下载源仅本次构建生效，退出即撤回，不执行go env -w，不修改校验策略。"
}
# 子进程隔离下载源；只用新构建成功的二进制启动，不回退执行旧产物。
build_workbench() {
  (
    local pending="$RUN_DIR/workbench.new" result
    set -o pipefail
    cd "$PROJECT_DIR/项目代码/服务端代码/后端代码" || fail '源码目录不可进入。'
    prepare_module_copy "$PROJECT_DIR/项目代码/服务端代码/后端代码" backend-build
    configure_go_module_source
    log_message '0;34' "构建｜$GO_EXECUTABLE｜项目代码/服务端代码/后端代码"
    GOROOT= GOWORK=off run_dependency_command - "$GO_EXECUTABLE" build -mod=readonly -buildvcs=false -o "$pending" -modfile="$MODULE_MODFILE" ./cmd/workbench 2>&1 | deploy_stage_output
    result=$?
    [ "$result" = 0 ] || fail "构建失败，不启动旧程序。日志：$LOG_FILE" "$result"
    [ -x "$pending" ] || fail '构建没有生成新的可执行文件，不启动旧程序。'
    mv "$pending" "$WORKBENCH_BINARY" || fail '无法替换本项目构建产物。'
  )
  local result=$?
  [ "$result" = 0 ] || exit "$result"
  deploy_state_seal "$WORKBENCH_BINARY" || fail '无法封存新构建程序指纹。'
}
# 用有界TCP连接探测任何已有监听，避免将非HTTP端口当作空闲。
assert_port_available() {
  local address="${1:-$WB_ADDR}" host port probe count=0 result
  host="${address%:*}"; port="${address##*:}"
  host="${host#\[}"; host="${host%\]}"
  /bin/bash -c 'exec 3<>"/dev/tcp/$1/$2"' _ "$host" "$port" >/dev/null 2>&1 &
  probe=$!
  while kill -0 "$probe" 2>/dev/null && [ "$count" -lt 20 ]; do sleep 0.05; count=$((count + 1)); done
  if kill -0 "$probe" 2>/dev/null; then
    kill -TERM "$probe" 2>/dev/null || true
    sleep 0.1
    kill -0 "$probe" 2>/dev/null && kill -KILL "$probe" 2>/dev/null || true
    fail '目标端口的TCP探测未及时完成，停止而不冒险复用。'
  fi
  wait "$probe"; result=$?
  [ "$result" != 0 ] || fail '目标端口已有TCP监听，本入口不会复用或停止它。'
}
# 监督子Shell先登记，再允许实际服务启动，父Shell强退也保留回收入口。
run_session_child() {
  local role="$1" child result=0
  shift
  zmodload zsh/system || return 1
  SESSION_CHILD_PID="${sysparams[pid]}"
  session_child_finish() {
    trap '' HUP INT TERM
    local candidate started command parent
    for candidate in $(/usr/bin/pgrep -P "$SESSION_CHILD_PID" 2>/dev/null); do
      started="$(LC_ALL=C ps -p "$candidate" -o lstart= 2>/dev/null | sed 's/^ *//')"
      command="$(LC_ALL=C ps -p "$candidate" -o command= 2>/dev/null)"
      parent="$(LC_ALL=C ps -p "$candidate" -o ppid= 2>/dev/null | tr -d ' ')"
      [ "$parent" != "$SESSION_CHILD_PID" ] || deploy_state_stop_identity "$candidate" "$started" "$command" || true
    done
  }
  # 显式exit会展开函数局部变量，归属PID保存在本监督子Shell的独立状态中。
  trap 'session_child_finish' EXIT
  trap 'exit 129' HUP
  trap 'exit 130' INT
  trap 'exit 143' TERM
  deploy_state_process "$role" "$SESSION_CHILD_PID"
  printf '%s\n' "$SESSION_CHILD_PID" > "$RUN_DIR/child-ready-$role" || return 1
  "$@" &
  child=$!
  wait "$child"; result=$?
  return "$result"
}
# 屏障仅核对本轮监督进程，不复用上一菜单的登记。
wait_session_child_ready() {
  local role="$1" pid="$2" count=0
  while [ "$(cat "$RUN_DIR/child-ready-$role" 2>/dev/null)" != "$pid" ]; do
    kill -0 "$pid" 2>/dev/null || return 1
    [ "$count" -lt 100 ] || return 1
    sleep 0.02; count=$((count + 1))
  done
}
# 在本地健康检查通过后才允许启动穿透，失败不复用其它已有服务。
verify_public_pages() {
  local base="$1" route http_code
  shift
  for route in / /admin/ /website/; do
    http_code="$(curl --disable --noproxy '*' --fail --silent --show-error --connect-timeout 2 --max-time 5 --output /dev/null --write-out '%{http_code}' "$@" "$base$route" 2>> "$LOG_FILE")" ||
      fail "网页访问检查失败｜$base$route；日志：$LOG_FILE"
    [ "$http_code" = 200 ] || fail "网页访问检查非 HTTP 200｜$base$route；日志：$LOG_FILE"
  done
}

# 后端以同一次校验的字节连接数据库，只有健康通过才登记摘要。
save_postgres_dsn_digest() {
  local digest="$1" settings="$DEPLOY_STATE_DIR/settings.tsv" temporary
  temporary="$(mktemp "$DEPLOY_STATE_DIR/.settings.XXXXXXXX")" || fail '无法暂存 PostgreSQL 配置摘要。'
  if ! { awk -F '\t' '$1 != "db_dsn_sha256"' "$settings" &&
      printf 'db_dsn_sha256\t%s\n' "$digest"; } > "$temporary" ||
      ! mv -- "$temporary" "$settings"; then
    rm -f -- "$temporary"
    fail '无法登记 PostgreSQL 配置摘要。'
  fi
}

start_and_check_backend() {
  local postgres_digest=''
  local -a postgres_arguments=()
  if [ "${WB_STORAGE_MODE:-}" = postgres ]; then
    postgres_digest="$(hash_file "$WB_POSTGRES_DSN_FILE")" || fail '无法读取 PostgreSQL 连接配置摘要。'
    printf '%s\n' "$postgres_digest" | grep -Eq '^[0-9a-f]{64}$' || fail 'PostgreSQL 连接配置摘要无效。'
    postgres_arguments=(-verify-postgres-dsn)
  fi
  command -v curl >/dev/null 2>&1 || fail '健康检查需要系统curl；不能只凭进程存在判定服务成功。'
  assert_port_available
  [ -z "$LAN_ADDR" ] || assert_port_available "$LAN_ADDR"
  WB_EXPECTED_POSTGRES_DSN_SHA256="$postgres_digest" run_session_child backend "$WORKBENCH_BINARY" "${postgres_arguments[@]}" >> "$LOG_FILE" 2>&1 &
  API_PID=$!
  wait_session_child_ready backend "$API_PID" || fail "本次后端监督进程提前退出或登记超时。日志：$LOG_FILE"
  local count=0 url="$(loopback_url)"
  local -a trust
  trust=()
  if [[ "$url" = https://* ]]; then trust=(--cacert "$RUN_DIR/lan-tls/root-ca.pem"); fi
  while [ "$count" -lt 60 ]; do
    kill -0 "$API_PID" 2>/dev/null || fail "本次后端提前退出。日志：$LOG_FILE"
    if curl --disable --noproxy '*' --fail --silent --connect-timeout 1 --max-time 2 "${trust[@]}" "$url/api/v38/healthz" > "$RUN_DIR/health.json" 2>/dev/null; then
      kill -0 "$API_PID" 2>/dev/null || fail '本次后端退出，拒绝将其它服务当成启动成功。'
      verify_public_pages "$url" "${trust[@]}"
      log_message '0;34' '本机健康通过｜工作台、管理端与项目官网'
      if [ -n "$LAN_URL" ]; then
        if ! curl --disable --noproxy '*' --fail --silent --show-error --connect-timeout 2 --max-time 5 --cacert "$RUN_DIR/lan-tls/root-ca.pem" "$LAN_URL/api/v38/healthz" > "$RUN_DIR/lan-health.json" 2>> "$LOG_FILE"; then
          fail "局域网 HTTPS 健康检查未通过，未发布手机地址。日志：$LOG_FILE"
        fi
        kill -0 "$API_PID" 2>/dev/null || fail '本次后端在 HTTPS 健康检查后退出。'
        verify_public_pages "$LAN_URL" "${trust[@]}"
        log_message '0;34' '局域网 HTTPS 健康通过；仅当前 Wi-Fi 地址，无隧道。'
      fi
      cleanup_lan_private_keys
      if [ -n "$postgres_digest" ]; then save_postgres_dsn_digest "$postgres_digest"; fi
      return 0
    fi
    sleep 0.25; count=$((count + 1))
  done
  fail "本机健康检查超时。日志：$LOG_FILE"
}
# 仅清除本次客户端继承的Tunnel环境配置，保留调用者环境。
run_quick_client() {
  local name
  for name in $(env | sed -n 's/^\(TUNNEL_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$name"; done
  exec "$CLOUDFLARED_EXECUTABLE" "$@"
}
# 仅本地模式连接免费Quick Tunnel，使用本次独立配置。
start_tunnel() {
  if [ "$DEPLOY_MODE" = server ]; then
    log_message '0;34' '服务器模式：没有建立穿透；对外HTTPS由部署方另行配置。'
    return 0
  fi
  [ "$DEPLOY_MODE" = local ] || return 0
  if ! grep -Eq '"mode"[[:space:]]*:[[:space:]]*"synthetic_demo"' "$RUN_DIR/health.json"; then
    disable_failed_tunnel '回环服务未报告合成演示模式'
    return 0
  fi
  local tool_result=0
  log_message '1;36' '开始｜核对与准备 Cloudflare Tunnel 工具'
  prepare_tunnel_tool || tool_result=$?
  [ "$tool_result" -lt 128 ] || exit "$tool_result"
  if [ "$tool_result" != 0 ]; then
    disable_failed_tunnel 'cloudflared 官方版本、安装更新或能力复检未完成，已有工具保留'
    return 0
  fi
  if ! printf '{}\n' > "$RUN_DIR/quick-empty.yml"; then
    disable_failed_tunnel '无法创建本次穿透配置'
    return 0
  fi
  run_session_child tunnel run_quick_client tunnel --config "$RUN_DIR/quick-empty.yml" --no-autoupdate \
    --url "$(loopback_url)" --origin-ca-pool "$RUN_DIR/lan-tls/root-ca.pem" --origin-server-name localhost > "$RUN_DIR/tunnel.log" 2>&1 &
  TUNNEL_PID=$!
  if ! wait_session_child_ready tunnel "$TUNNEL_PID"; then
    disable_failed_tunnel '穿透监督进程提前退出或登记超时'
    return 0
  fi
  log_message '0;34' '正在建立Quick Tunnel；无账号／域名费用，随机地址、无可用性保证，大陆网络需实测。'
}
# 二维码仅由独立锁定模块在本机生成；辅助功能失败不影响业务启动。
prepare_access_qr() {
  QR_BINARY="$RUN_DIR/qr-access"
  if ! (
    set -o pipefail
    cd "$RUN_DIR/qr-src" || exit 1
    prepare_module_copy "$RUN_DIR/qr-src" qr-build
    configure_go_module_source
    log_message '0;34' '二维码依赖来源｜github.com/skip2/go-qrcode；版本与校验见脚本内嵌的 go.mod、go.sum。'
    GOROOT= GOWORK=off run_dependency_command - "$GO_EXECUTABLE" build -mod=readonly -buildvcs=false -o "$QR_BINARY" -modfile="$MODULE_MODFILE" . 2>&1 | deploy_stage_output
  ); then
    QR_BINARY=''
    log_message '1;31' '二维码工具未能构建；保留完整URL，后端与隧道继续按原流程运行。'
  fi
}
# 地址变化或退出时撤销旧展示页，避免把旧码继续当成本次入口。
expire_access_qr() {
  if [ -n "$QR_PAGE" ] && [ -x "$QR_BINARY" ]; then
    "$QR_BINARY" --expire --output-dir "$(dirname "$QR_PAGE")" >> "$LOG_FILE" 2>&1 || log_message '1;31' '旧二维码页失效标记失败；请停止使用之前的码。'
  fi
  QR_PAGE=''
}
# 展示各端完整URL；终端不足宽或无颜色时用本地页面和SVG扫码。
show_access_qr() {
  local base="${PUBLIC_URL%/}" width=0 output local_url="$(loopback_url)" ca_fingerprint entry
  local -a entries=() qr_args
  expire_access_qr
  if [ -n "$base" ]; then
    entries+=("公网｜用户／工程师工作台|$base/" "公网｜管理端|$base/admin/" "公网｜项目官网|$base/website/")
  fi
  if [ -n "$LAN_URL" ]; then
    entries+=("同一 Wi-Fi｜用户／工程师工作台及手机调试地址|$LAN_URL/" "同一 Wi-Fi｜管理端|$LAN_URL/admin/" "同一 Wi-Fi｜项目官网|$LAN_URL/website/")
    log_message '0;34' "手机先安装本轮根证书｜$RUN_DIR/lan-tls/root-ca.cer"
    log_message '0;34' 'iPhone：设置 → 通用 → 关于本机 → 证书信任设置，启用本轮根证书。'
    log_message '0;34' 'iPhone Debug App：登录页右上角齿轮 → 服务地址 → 保存连接设置，再重新登录。'
  fi
  log_message '0;34' "仅本机地址｜用户／工程师工作台｜$local_url/"
  log_message '0;34' "仅本机地址｜管理端｜$local_url/admin/；手机不可通过回环地址访问。"
  if [[ "$local_url" = https://* ]]; then
    log_message '0;34' "仅本机地址｜项目官网｜$local_url/website/"
  else
    log_message '0;34' '服务器官网使用部署方配置的正式 HTTPS 代理地址。'
  fi
  if [[ "$local_url" = https://* && -z "$base" ]]; then
    log_message '0;34' "直接打开本机 HTTPS 时，请在钥匙串信任此调试 CA｜$RUN_DIR/lan-tls/root-ca.cer"
    if [ -f "$RUN_DIR/lan-tls/root-ca.cer" ] && ca_fingerprint="$(hash_file "$RUN_DIR/lan-tls/root-ca.cer")"; then
      log_message '0;34' "调试 CA SHA-256｜$ca_fingerprint"
    fi
  fi
  [ "${#entries[@]}" -gt 0 ] || return 0
  if [ -n "$QR_BINARY" ] && [ -x "$QR_BINARY" ]; then
    QR_GENERATION=$((QR_GENERATION + 1))
    output="$RUN_DIR/access-qr-$QR_GENERATION"
    qr_args=(--output-dir "$output" --title '维修平台访问入口')
    for entry in "${entries[@]}"; do qr_args+=(--entry "$entry"); done
    if [ "$OUTPUT_COLOR" = 1 ]; then
      width="${COLUMNS:-0}"
      if command -v tput >/dev/null 2>&1; then width="$(tput cols 2>/dev/null)"; fi
      case "$width" in ''|*[!0-9]*) width=0;; esac
      qr_args+=(--ansi)
    fi
    if "$QR_BINARY" "${qr_args[@]}" --terminal-width "$width" > "$RUN_DIR/access-qr-output" 2>&1 &&
       [ -f "$output/index.html" ]; then
      QR_PAGE="$output/index.html"
      jobs_url_format "$OUTPUT_COLOR" 1 "$LOG_FILE" < "$RUN_DIR/access-qr-output"
      return 0
    fi
    log_message '1;31' "二维码生成失败；保留完整URL，服务继续运行。请勿使用之前的码。诊断：$RUN_DIR/access-qr-output"
  fi
  for entry in "${entries[@]}"; do
    log_message '0;34' "${entry%|*}｜${entry##*|}"
  done
}

# 仅在当前用户的私有会话中保存合成默认账号；不写入部署日志或扫码页。
save_private_demo_credentials() {
  local report="$RUN_DIR/本轮调试凭据.txt"
  [ -d "$RUN_DIR" ] && [ ! -L "$RUN_DIR" ] &&
    [ "$(/usr/bin/stat -f '%Lp:%u' "$RUN_DIR")" = "700:$EUID" ] &&
    [ ! -e "$report" ] && [ ! -L "$report" ] || return 1
  (umask 077; set -C; printf '%s\n' '本轮合成演示｜仅供本机操作者' \
    "仅本机管理端：$(loopback_url)/admin/" '管理员账户：admin' '管理员密码：1234' > "$report") || return 1
  log_message '0;34' "本轮调试凭据｜$report"
}

# 结果只显示本轮已核验的访问地址；合成账号只给当前终端与私有会话。
show_deployment_result() {
  if [ "$DEPLOYMENT_RESULT_SHOWN" = 0 ]; then
    local mode
    case "$DEPLOY_MODE" in
      private) mode='本机调试';;
      lan) mode='同一 Wi-Fi 真机调试';;
      local) mode='公网演示';;
      *) mode='正式部署';;
    esac
    log_message '1;31' '━━━━━━━━━━ 部署结果 ━━━━━━━━━━'
    log_message '1' "部署主机：$(/usr/bin/uname -m) · macOS $(/usr/bin/sw_vers -productVersion)"
    log_message '0' "部署时间：$(/bin/date '+%Y-%m-%d %H:%M:%S %Z')"
    log_message '1;31' "部署模式：$mode"
    if [ -n "$PUBLIC_URL" ]; then
      log_message '1' '内网穿透：已启用 Cloudflare Tunnel'
    else
      log_message '1' '内网穿透：未启用'
    fi
    DEPLOYMENT_RESULT_SHOWN=1
    show_access_qr
    if [ "$DEPLOY_MODE" != server ] && [ -t 0 ] && [ -t 1 ] &&
       grep -Eq '"mode"[[:space:]]*:[[:space:]]*"synthetic_demo"' "$RUN_DIR/health.json"; then
      save_private_demo_credentials || true
      display_line '1;31' '合成演示默认管理员账户：admin'
      display_line '1;31' '合成演示默认管理员密码：1234'
    fi
    return 0
  fi
  show_access_qr
}

# 在后台显示地址选择器，让主循环继续监控后端与隧道。
start_browser_menu() {
  local header local_url="$(loopback_url)"
  {
    printf 'result\t返回部署结果\n'
    if [ -n "$PUBLIC_URL" ]; then
      printf 'public\t公网｜用户／工程师工作台｜%s/\n' "$PUBLIC_URL"
      printf 'public-admin\t公网｜管理端｜%s/admin/\n' "$PUBLIC_URL"
      printf 'public-website\t公网｜项目官网｜%s/website/\n' "$PUBLIC_URL"
    fi
    if [ -n "$LAN_URL" ]; then
      printf 'lan\t同一 Wi-Fi｜用户／工程师工作台｜%s/\n' "$LAN_URL"
      printf 'lan-admin\t同一 Wi-Fi｜管理端｜%s/admin/\n' "$LAN_URL"
      printf 'lan-website\t同一 Wi-Fi｜项目官网｜%s/website/\n' "$LAN_URL"
    fi
    printf 'local\t本机｜用户／工程师工作台｜%s/\n' "$local_url"
    printf 'local-admin\t本机管理端｜%s/admin/\n' "$local_url"
    if [[ "$local_url" = https://* ]]; then
      printf 'local-website\t本机项目官网｜%s/website/\n' "$local_url"
    fi
    if [[ "$local_url" = https://* ]]; then
      printf 'trust\t在钥匙串中打开本机调试 CA\n'
    fi
    if [ -n "$QR_PAGE" ]; then printf 'qr\t打开扫码页面（各端二维码与原始URL）\n'; fi
  } > "$RUN_DIR/browser-links.tsv" || fail '无法准备网页地址菜单。'
  header=$'回车：交给默认浏览器打开；打开后可继续选择。\n本机地址只供这台电脑访问。'
  if [ -n "$PUBLIC_URL" ]; then
    header+=$'\n公网地址已公开，仅用合成数据。'
  fi
  if [ -n "$LAN_URL" ]; then header+=$'\n手机调试设置中的服务地址：'"$LAN_URL"; fi
  header+=$'\nEsc 返回部署结果，服务继续；回车重新打开。Ctrl+C 停止服务。'
  FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' \
    run_session_child menu "$FZF_EXECUTABLE" --no-sort --no-multi --delimiter='\t' --with-nth=2 --no-height --border \
      --expect=esc,ctrl-c --prompt='打开网页 > ' --header="$header" \
      < "$RUN_DIR/browser-links.tsv" > "$RUN_DIR/browser-selection" &
  BROWSER_MENU_PID=$!
  wait_session_child_ready menu "$BROWSER_MENU_PID" || fail "本次菜单监督进程提前退出或登记超时。日志：$LOG_FILE"
}
# 处理一次选择，浏览器打开失败也不停止服务或阻止再次选择。
handle_browser_menu_result() {
  local result selection key row action url browser_url
  wait "$BROWSER_MENU_PID"; result=$?; BROWSER_MENU_PID=''
  selection="$(cat "$RUN_DIR/browser-selection")"
  key="${selection%%$'\n'*}"
  if [ "$key" = ctrl-c ]; then exit 130; fi
  if [ "$key" = esc ] || [ "$result" = 1 ] || [ "$result" = 130 ] || [ -z "$selection" ]; then
    BROWSER_MENU_PAUSED=1
    log_message '0;34' '服务运行中。按回车重新打开运行菜单，Ctrl+C 停止本轮服务。'
    return 0
  fi
  if [ "$result" != 0 ]; then
    BROWSER_MENU_PAUSED=1
    log_message '1;31' "网页选择器退出码$result；服务继续运行，回车重试菜单，Ctrl+C停止。"
    return 0
  fi
  row="${selection#*$'\n'}"
  action="${row%%$'\t'*}"
  case "$key:$action" in
    :public) url="$PUBLIC_URL";;
    :public-admin) url="$PUBLIC_URL/admin/";;
    :public-website) url="$PUBLIC_URL/website/";;
    :lan) url="$LAN_URL/";;
    :lan-admin) url="$LAN_URL/admin/";;
    :lan-website) url="$LAN_URL/website/";;
    :local) url="$(loopback_url)/";;
    :local-website)
      url="$(loopback_url)/website/"
      [[ "$url" = https://* ]] || return 0;;
    :local-admin) url="$(loopback_url)/admin/";;
    :trust) url="$RUN_DIR/lan-tls/root-ca.cer";;
    :qr) url="$QR_PAGE";;
    :result|:pause)
      BROWSER_MENU_PAUSED=1
      log_message '0;34' '服务运行中。按回车重新打开运行菜单，Ctrl+C 停止本轮服务。'
      return 0;;
    *)
      BROWSER_MENU_PAUSED=1
      log_message '1;31' '网页选择结果无效，没有打开网页；服务继续运行，回车重新选择。'
      return 0;;
  esac
  browser_url="$url"
  if [ "$action" = local-admin ] && [ "$DEPLOY_MODE" != server ] &&
     [[ "$url" =~ '^https://(127[.]0[.]0[.]1|localhost|\[::1\]):[0-9]+/admin/$' ]] &&
     [ -z "${SSH_CONNECTION:-}" ] && [ "$(/usr/bin/stat -f %u /dev/console)" = "$EUID" ] &&
     grep -Eq '"mode"[[:space:]]*:[[:space:]]*"synthetic_demo"' "$RUN_DIR/health.json"; then
    browser_url="$url#repair-demo-admin"
  fi
  if [ -n "$url" ] && open "$browser_url" 2>> "$LOG_FILE"; then
    log_message '0;34' "已交给默认浏览器打开：$url；可继续选择其它地址。"
  else
    log_message '1;31' "未能打开网页：$url；服务继续运行，可在菜单中重选。"
  fi
}
# 隧道失败撤销公网入口；已通过验证的本机服务继续由本轮管理。
disable_failed_tunnel() {
  local reason="$1" started command
  stop_deploy_stage_timer
  if [ -n "$TUNNEL_PID" ]; then
    if kill -0 "$TUNNEL_PID" 2>/dev/null; then
      local owner_id
      owner_id="$(LC_ALL=C ps -p "$TUNNEL_PID" -o ppid= 2>/dev/null | tr -d ' ')"
      if [ "$owner_id" = "$$" ]; then
        started="$(LC_ALL=C ps -p "$TUNNEL_PID" -o lstart= 2>/dev/null | sed 's/^ *//')"
        command="$(LC_ALL=C ps -p "$TUNNEL_PID" -o command= 2>/dev/null)"
        deploy_state_stop_identity "$TUNNEL_PID" "$started" "$command" || fail '本次穿透进程未能安全退出；停止本次会话。'
      fi
    fi
    wait "$TUNNEL_PID" 2>/dev/null || true
    TUNNEL_PID=''
  fi
  if [ -n "$BROWSER_MENU_PID" ]; then
    kill -TERM "$BROWSER_MENU_PID" 2>/dev/null || true
    wait "$BROWSER_MENU_PID" 2>/dev/null || true
    BROWSER_MENU_PID=''
  fi
  PUBLIC_URL=''
  show_deployment_result
  log_message '1;33' "公网穿透不可用｜$reason；本机服务继续运行。查看 $RUN_DIR/tunnel.log；可先使用本机地址，重新部署可重试穿透。"
  finish_deploy_timing
}

# 清除仅影响当前探针的信任覆盖，实际访问 Tunnel 域名并核对业务响应。
verify_tunnel_entry() (
  local address="$1" route http_code health curl_bin
  unset CURL_CA_BUNDLE SSL_CERT_FILE SSL_CERT_DIR
  curl_bin=/usr/bin/curl
  for route in / /admin/ /website/; do
    http_code="$("$curl_bin" --disable --proto '=https' --noproxy '*' --fail --silent --show-error --connect-timeout 2 --max-time 5 --output /dev/null --write-out '%{http_code}' "$address$route" 2>> "$LOG_FILE")" || return 1
    [ "$http_code" = 200 ] || return 1
  done
  health="$("$curl_bin" --disable --proto '=https' --noproxy '*' --fail --silent --show-error --connect-timeout 2 --max-time 5 "$address/api/v38/healthz" 2>> "$LOG_FILE")" || return 1
  printf '%s\n' "$health" | grep -Eq '"status"[[:space:]]*:[[:space:]]*"ok"' &&
    printf '%s\n' "$health" | grep -Eq '"mode"[[:space:]]*:[[:space:]]*"synthetic_demo"'
)

# 监控本机服务及各访问入口；公网通道失败时保留本机菜单。
monitor_processes() {
  local shown=0 elapsed=0 tunnel_started="$SECONDS" address result resume_menu timeout_seconds="${WB_TUNNEL_START_TIMEOUT:-45}"
  if [ "$DEPLOY_MODE" = local ]; then
    case "$timeout_seconds" in ''|*[!0-9]*) fail 'WB_TUNNEL_START_TIMEOUT须为1..600整数。';; esac
    [ "$timeout_seconds" -gt 0 ] && [ "$timeout_seconds" -le 600 ] || fail 'WB_TUNNEL_START_TIMEOUT须为1..600整数。'
  fi
  if [ -n "$TUNNEL_PID" ]; then start_deploy_stage_timer '等待 Tunnel HTTPS 和入口检查' "$tunnel_started"; fi
  while kill -0 "$API_PID" 2>/dev/null; do
    if [ -n "$TUNNEL_PID" ]; then
      if ! kill -0 "$TUNNEL_PID" 2>/dev/null; then
        disable_failed_tunnel '穿透进程已退出'
        continue
      fi
      address="$(grep -Eo 'https://[a-zA-Z0-9-]+\.trycloudflare\.com' "$RUN_DIR/tunnel.log" 2>/dev/null | tail -1)"
      if [ -n "$address" ] && [ "$address" != "$PUBLIC_URL" ] && verify_tunnel_entry "$address"; then
        if [ -n "$BROWSER_MENU_PID" ]; then kill -TERM "$BROWSER_MENU_PID" 2>/dev/null || true; wait "$BROWSER_MENU_PID" 2>/dev/null || true; BROWSER_MENU_PID=''; fi
        stop_deploy_stage_timer
        PUBLIC_URL="$address"
        log_message '1;32' "Tunnel 公信 HTTPS、网页和健康 API 通过｜$address"
        show_deployment_result
        log_message '0;34' "隧道日志：$RUN_DIR/tunnel.log；请用手机移动网络核验登录、真实写入及刷新重读。"
        shown=1
        finish_deploy_timing
        open_deployment_website "$PUBLIC_URL"
      elif [ "$shown" = 0 ]; then
        elapsed=$((SECONDS - tunnel_started))
        if [ "$elapsed" -ge "$timeout_seconds" ]; then
          disable_failed_tunnel "$timeout_seconds 秒内未取得通过公信 HTTPS 核验的入口"
          continue
        fi
      fi
    fi
    if [ -z "$TUNNEL_PID" ] || [ "$shown" = 1 ]; then
      if [ -n "$BROWSER_MENU_PID" ]; then
        if ! kill -0 "$BROWSER_MENU_PID" 2>/dev/null; then handle_browser_menu_result; fi
      elif [ "$BROWSER_MENU_PAUSED" = 1 ]; then
        if [ -t 0 ] && IFS= read -r -t 0.1 resume_menu && [ -z "$resume_menu" ]; then BROWSER_MENU_PAUSED=0; fi
      else
        start_browser_menu
      fi
    fi
    sleep 0.5
  done
  stop_deploy_stage_timer
  wait "$API_PID"; result=$?; API_PID=''
  [ "$result" = 0 ] || fail "本次后端退出码：$result。" "$result"
}

# 首次部署的原点清单跨重启保留；状态文件仅解析字段，绝不作为脚本执行。
deploy_state_value() {
  awk -F '\t' -v key="$1" '$1==key {sub(/^[^\t]*\t/,"");print;exit}' "$DEPLOY_STATE_DIR/settings.tsv"
}
# 规范化机器路径，并拒绝控制字符或未解析的穿越片段。
deploy_state_path() {
  local value="$1" suffix='' parent
  case "$value" in */../*|*/./*|*/..|*/.) return 1;; ''|*$'\n'*|*$'\r'*|*$'\t'*) return 1;; /*) ;; *) value="$PROJECT_DIR/$value";; esac
  while [ ! -d "$value" ]; do
    parent="$(dirname "$value")"; [ "$parent" != "$value" ] || return 1
    suffix="/$(basename "$value")$suffix"; value="$parent"
  done
  printf '%s%s\n' "$(cd -P "$value" && pwd)" "$suffix"
}
# 为普通文件或无链接目录生成稳定内容摘要。
deploy_state_digest() {
  local target="$1"
  [ ! -L "$target" ] || return 1
  if [ -f "$target" ]; then hash_file "$target"; return; fi
  [ -d "$target" ] || { printf '%s\n' absent; return; }
  [ -z "$(find "$target" -type l -print -quit)" ] || return 1
  (cd "$target" && { if command -v shasum >/dev/null 2>&1; then find . -type f -exec shasum -a 256 {} +; else find . -type f -exec sha256sum {} +; fi; find . -type d -print; } | LC_ALL=C sort | { if command -v shasum >/dev/null 2>&1; then shasum -a 256; else sha256sum; fi; } | awk '{print $1}')
}
# 首次修改前保留原件与原点类别，后续部署不覆盖。
deploy_state_track() {
  local kind="$1" target="$2" number before=absent backup='-' signature
  [ ! -L "$target" ] || fail "清单对象是软链接，停止：$target"
  awk -F '\t' -v p="$target" '$2==p{found=1}END{exit !found}' "$DEPLOY_STATE_DIR/artifacts.tsv" && return 0
  number="$(wc -l < "$DEPLOY_STATE_DIR/artifacts.tsv" | tr -d ' ')"
  if [ -e "$target" ]; then
    before=existing; backup="previous/$number"
    cp -pR "$target" "$DEPLOY_STATE_DIR/$backup" || fail '无法保存部署前原件，停止修改。'
    deploy_state_digest "$DEPLOY_STATE_DIR/$backup" > "$DEPLOY_STATE_DIR/$backup.sha256" || fail '无法验证原件副本。'
  fi
  signature="$(deploy_state_digest "$target")" || fail '无法计算部署前原件指纹。'
  printf '%s\t%s\t%s\t%s\t%s\n' "$kind" "$target" "$before" "$backup" "$signature" >> "$DEPLOY_STATE_DIR/artifacts.tsv" || fail '无法保存原点清单。'
}
# 原子更新本次部署完成后的资源摘要。
deploy_state_seal() {
  local target="$1" signature pending
  [ -n "$DEPLOY_STATE_DIR" ] && [ -f "$DEPLOY_STATE_DIR/artifacts.tsv" ] || return 0
  signature="$(deploy_state_digest "$target")" || return 1
  pending="$DEPLOY_STATE_DIR/artifacts.pending.$$"
  awk -F '\t' -v OFS='\t' -v p="$target" -v s="$signature" '$2==p{$5=s}{print}' "$DEPLOY_STATE_DIR/artifacts.tsv" > "$pending" && mv "$pending" "$DEPLOY_STATE_DIR/artifacts.tsv"
}
# 把进程PID、启动时间与完整命令作为归属证据保存。
deploy_state_process() {
  [ -n "$DEPLOY_STATE_DIR" ] && [ -f "$DEPLOY_STATE_DIR/processes.tsv" ] || return 0
  local role="$1" pid="$2" started command pending
  [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null || return 0
  started="$(LC_ALL=C ps -p "$pid" -o lstart= | sed 's/^ *//')"
  command="$(LC_ALL=C ps -p "$pid" -o command=)"
  case "$command$started" in *$'\t'*|*$'\n'*) fail '进程身份含不支持的控制字符。';; esac
  pending="$DEPLOY_STATE_DIR/processes.pending.$$"
  awk -F '\t' -v r="$role" '$1!=r' "$DEPLOY_STATE_DIR/processes.tsv" > "$pending" || fail '无法读取进程归属清单。'
  printf '%s\t%s\t%s\t%s\n' "$role" "$pid" "$started" "$command" >> "$pending" && mv "$pending" "$DEPLOY_STATE_DIR/processes.tsv" || fail '无法记录进程身份。'
}
# 记录首次部署前不存在的父目录；撤回时只尝试清理这些空目录。
deploy_state_missing_parents() {
  local dir
  if [ -n "$MISSING_RUNTIME_PARENTS" ]; then printf '%s\n' "$MISSING_RUNTIME_PARENTS" >> "$DEPLOY_STATE_DIR/missing-parents.tsv"; fi
  for dir in "$(dirname "$PROJECT_ENV_DIR")" "$(dirname "$(deploy_state_value data_dir)")" "$(dirname "$(deploy_state_value key_file)")"; do
    while [ ! -e "$dir" ]; do
      printf '%s\n' "$dir" >> "$DEPLOY_STATE_DIR/missing-parents.tsv" || fail '无法记录原本不存在的父目录。'
      dir="$(dirname "$dir")"
    done
  done
}

# 核对身份和僵尸状态，旧PID被复用时不向新进程发送信号。
deploy_state_same_process() {
  local pid="$1" started="$2" command="$3" current_started current_command state
  case "$pid" in ''|*[!0-9]*) return 1;; esac
  current_started="$(LC_ALL=C ps -p "$pid" -o lstart= 2>/dev/null | sed 's/^ *//')"
  current_command="$(LC_ALL=C ps -p "$pid" -o command= 2>/dev/null)"
  state="$(LC_ALL=C ps -p "$pid" -o stat= 2>/dev/null)"
  case "$state" in *Z*) return 1;; esac
  [ -n "$started" ] && [ -n "$command" ] && [ "$started" = "$current_started" ] && [ "$command" = "$current_command" ]
}
# 每次发信号前重新核对；宽限后仍只处理同一身份。
deploy_state_stop_identity() {
  local pid="$1" started="$2" command="$3" count=0
  deploy_state_same_process "$pid" "$started" "$command" || return 0
  kill -TERM "$pid" 2>/dev/null || return 1
  while deploy_state_same_process "$pid" "$started" "$command" && [ "$count" -lt 50 ]; do sleep 0.1; count=$((count + 1)); done
  if deploy_state_same_process "$pid" "$started" "$command"; then kill -KILL "$pid" 2>/dev/null || return 1; fi
  count=0
  while deploy_state_same_process "$pid" "$started" "$command" && [ "$count" -lt 30 ]; do sleep 0.1; count=$((count + 1)); done
  deploy_state_same_process "$pid" "$started" "$command" && return 1
  wait "$pid" 2>/dev/null || true
  return 0
}
# 交接锁由内核释放；锁文件留在临时目录，不借删锁实现互斥。
deploy_state_acquire_handoff() {
  local key lock_file
  zmodload zsh/system || fail '无法加载系统文件锁，未停止旧实例。'
  key="$(printf '%s' "$RUNTIME_ROOT" | shasum -a 256 | awk '{print $1}')"
  lock_file="${TMPDIR:-/tmp}/repair-deploy-handoff-$UID-$key.lock"
  [ ! -L "$lock_file" ] && { [ ! -e "$lock_file" ] || { [ -f "$lock_file" ] && [ -O "$lock_file" ]; }; } || fail '交接锁归属异常。'
  if [ ! -e "$lock_file" ]; then (set -C; : > "$lock_file") 2>/dev/null || { [ -f "$lock_file" ] && [ ! -L "$lock_file" ] && [ -O "$lock_file" ]; } || fail '无法创建交接锁。'; fi
  zsystem flock -t 30 -f DEPLOY_HANDOFF_FD "$lock_file" || fail '另一轮启动或反部署正在交接，请稍后重试。'
}
deploy_state_release_handoff() {
  if [ -n "$DEPLOY_HANDOFF_FD" ]; then
    zsystem flock -u "$DEPLOY_HANDOFF_FD" 2>/dev/null || true
    DEPLOY_HANDOFF_FD=''
  fi
}
retained_lan_storage_matches() {
  local marker="$RUNTIME_ROOT/.retained-lan-settings.tsv"
  [ -f "$marker" ] && [ ! -L "$marker" ] && [ -O "$marker" ] || return 1
  awk -F '\t' -v project="$PROJECT_DIR" -v runtime="$RUNTIME_ROOT" -v cache="$PROJECT_ENV_DIR" '
    $1 == "project_root" && $2 == project { p++ }
    $1 == "runtime_root" && $2 == runtime { r++ }
    $1 == "project_env" && $2 == cache { c++ }
    $1 == "data_dir" && $2 == runtime "/data" { d++ }
    $1 == "key_file" && $2 == runtime "/keys/storage.key" { k++ }
    $1 == "storage" && $2 == "postgres" { s++ }
    $1 == "db_dsn" && $2 == runtime "/postgres.dsn" { b++ }
    END { exit !(p == 1 && r == 1 && c == 1 && d == 1 && k == 1 && s == 1 && b == 1) }
  ' "$marker"
}
# 只有模式已确认才停旧；旧清单与当前项目必须逐项吻合。
deploy_state_handoff_previous() {
  local owner='' lock_snapshot='' inode='' identity='' role pid started command old_supervisor=''
  [ ! -L "$DEPLOY_OPERATION_LOCK" ] || fail '操作锁是软链接，保留现场。'
  if [ -e "$DEPLOY_OPERATION_LOCK" ]; then
    [ -d "$DEPLOY_OPERATION_LOCK" ] && [ -O "$DEPLOY_OPERATION_LOCK" ] && [ -f "$DEPLOY_OPERATION_LOCK/owner" ] && [ ! -L "$DEPLOY_OPERATION_LOCK/owner" ] || fail '旧操作锁缺少可核验归属，保留现场。'
    owner="$(cat "$DEPLOY_OPERATION_LOCK/owner")"
    case "$owner" in ''|*[!0-9]*) fail '旧操作锁PID无效。';; esac
    inode="$(ls -di "$DEPLOY_OPERATION_LOCK" | awk '{print $1}')"
    if [ -e "$DEPLOY_OPERATION_LOCK/identity.tsv" ]; then
      [ -f "$DEPLOY_OPERATION_LOCK/identity.tsv" ] && [ ! -L "$DEPLOY_OPERATION_LOCK/identity.tsv" ] || fail '操作锁身份文件异常。'
      identity="$(cat "$DEPLOY_OPERATION_LOCK/identity.tsv")"
      case "$identity" in $'deployment\t'*) ;; *) fail '存在反部署事务或未知操作锁，未停止任何进程。';; esac
    fi
    lock_snapshot="$owner|$identity"
  fi
  if [ ! -e "$DEPLOY_STATE_DIR" ]; then
    [ -z "$owner" ] || fail '旧锁没有配套部署清单，不能推测归属。'
    if [ "$ISOLATED_DEBUG_RUNTIME" = 1 ] && [ "$MIGRATED_POSTGRES_PROFILE" != 1 ]; then
      if [ -e "$RUNTIME_ROOT/data" ] || [ -e "$RUNTIME_ROOT/keys" ]; then
        retained_lan_storage_matches || fail '局域网运行目录已有未登记的数据或密钥；请使用独立目录。'
      fi
    fi
    return 0
  fi
  [ -d "$DEPLOY_STATE_DIR" ] && [ ! -L "$DEPLOY_STATE_DIR" ] || fail '旧部署状态目录异常。'
  for role in settings.tsv processes.tsv artifacts.tsv; do
    [ -f "$DEPLOY_STATE_DIR/$role" ] && [ ! -L "$DEPLOY_STATE_DIR/$role" ] && [ -O "$DEPLOY_STATE_DIR/$role" ] || fail '旧部署清单缺失或归属异常。'
  done
  [ "$(deploy_state_value schema)" = 1 ] && [ "$(deploy_state_value project_root)" = "$PROJECT_DIR" ] && [ "$(deploy_state_value runtime_root)" = "$RUNTIME_ROOT" ] && [ "$(deploy_state_value env_root)" = "$ENV_ROOT" ] || fail '旧部署不属于当前项目或配置，保留原实例。'
  if [ "$ISOLATED_DEBUG_RUNTIME" = 1 ]; then
    [ "$(deploy_state_value project_env)" = "$PROJECT_ENV_DIR" ] &&
      [ "$(deploy_state_value storage)" = postgres ] &&
      [ "$(deploy_state_value db_dsn)" = "$WB_POSTGRES_DSN_FILE" ] &&
      [ "$(deploy_state_value data_dir)" = "$RUNTIME_ROOT/data" ] &&
      [ "$(deploy_state_value key_file)" = "$RUNTIME_ROOT/keys/storage.key" ] ||
      fail '现有部署清单不是本项目的局域网合成资料配置，请使用独立目录。'
  fi
  [ "$(deploy_state_value storage)" = postgres ] &&
    [ "$(deploy_state_value db_dsn)" = "$WB_POSTGRES_DSN_FILE" ] ||
    fail '旧实例存储与本轮 PostgreSQL 配置不同；请先迁移到独立运行目录。'
  [ ! -e "$DEPLOY_STATE_DIR/undeploy-operation.tsv" ] && [ ! -e "$DEPLOY_STATE_DIR/restoring.tsv" ] || fail '存在未完成的反部署／恢复事务，请从反部署入口续跑。'
  cp -p "$DEPLOY_STATE_DIR/processes.tsv" "$RUN_DIR/previous-processes.tsv" || fail '无法保存旧进程交接快照。'
  while IFS=$'\t' read -r role pid started command; do
    case "$role" in supervisor|backend|tunnel|menu|guardian) ;; *) fail '旧进程清单包含未知角色，未停止旧实例。';; esac
    case "$pid" in ''|*[!0-9]*) fail '旧进程清单PID无效。';; esac
    [ -n "$started" ] && [ -n "$command" ] || fail '旧进程身份不完整。'
    if [ "$role" = supervisor ]; then
      old_supervisor="$pid"
      [ -z "$owner" ] || [ "$owner" = "$pid" ] || { [ -z "$identity" ] && [ -z "$(LC_ALL=C ps -p "$owner" -o lstart= 2>/dev/null)" ]; } || fail '操作锁与旧部署入口不一致，保留现场。'
      if [ -n "$identity" ]; then [ "$identity" = "$(printf 'deployment\t%s\t%s\t%s' "$pid" "$started" "$command")" ] || fail '操作锁身份与清单不一致。'; fi
    fi
  done < "$RUN_DIR/previous-processes.tsv"
  [ -z "$owner" ] || [ -n "$old_supervisor" ] || { [ -z "$(LC_ALL=C ps -p "$owner" -o lstart= 2>/dev/null)" ] || fail '旧锁持有者仍在运行且无入口身份，保留现场。'; }
  while IFS=$'\t' read -r role pid started command; do
    [ "$role" != supervisor ] || { deploy_state_stop_identity "$pid" "$started" "$command" || fail '旧部署入口未退出，保留锁与原实例。'; }
  done < "$RUN_DIR/previous-processes.tsv"
  while IFS=$'\t' read -r role pid started command; do
    [ "$role" = supervisor ] || { deploy_state_stop_identity "$pid" "$started" "$command" || fail '旧部署子进程未退出，未开始新部署。'; }
  done < "$RUN_DIR/previous-processes.tsv"
  if [ -n "$owner" ] && [ -d "$DEPLOY_OPERATION_LOCK" ]; then
    [ ! -L "$DEPLOY_OPERATION_LOCK" ] && [ "$inode" = "$(ls -di "$DEPLOY_OPERATION_LOCK" | awk '{print $1}')" ] && [ "$lock_snapshot" = "$(cat "$DEPLOY_OPERATION_LOCK/owner" 2>/dev/null)|$(cat "$DEPLOY_OPERATION_LOCK/identity.tsv" 2>/dev/null)" ] || fail '交接期间锁已变化，保留现场。'
    [ -z "$(find "$DEPLOY_OPERATION_LOCK" -mindepth 1 -maxdepth 1 ! -name owner ! -name identity.tsv -print)" ] || fail '旧锁含未知内容，保留现场。'
    [ ! -e "$DEPLOY_OPERATION_LOCK/identity.tsv" ] || rm -- "$DEPLOY_OPERATION_LOCK/identity.tsv" || fail '无法释放已失效的身份记录。'
    rm -- "$DEPLOY_OPERATION_LOCK/owner" && rmdir "$DEPLOY_OPERATION_LOCK" || fail '无法释放已核验的失效锁。'
    log_message '0;34' '已核验并回收上次部署失效锁，业务数据保留。'
  fi
  [ -z "$old_supervisor" ] || log_message '0;34' '同项目旧部署已停止，开始本轮部署；后续取消或失败不会自动恢复旧进程。'
}
# 选择模式后才进入串行交接与原点写入。
deploy_state_begin_selected() {
  deploy_state_acquire_handoff
  if [ "$ISOLATED_DEBUG_RUNTIME" = 1 ]; then
    local target
    for target in "$RUNTIME_ROOT/data" "$RUNTIME_ROOT/keys" "$RUNTIME_ROOT/keys/storage.key"; do
      [ ! -L "$target" ] || fail '局域网合成数据或密钥路径是软链接，保留现场。'
    done
  fi
  deploy_state_handoff_previous
  deploy_state_initialize "$RUNTIME_EXISTED"
  deploy_state_start_guardian
}
# 主入口或其宿主异常消失后，独立监护仅回收匹配本轮清单的进程。
deploy_state_start_guardian() {
  local owner="$$" owner_started owner_command parent="$PPID" parent_started parent_command
  owner_started="$(LC_ALL=C ps -p "$owner" -o lstart= | sed 's/^ *//')"
  owner_command="$(LC_ALL=C ps -p "$owner" -o command=)"
  parent_started="$(LC_ALL=C ps -p "$parent" -o lstart= | sed 's/^ *//')"
  parent_command="$(LC_ALL=C ps -p "$parent" -o command=)"
  (
    trap '' HUP
    trap - INT TERM EXIT
    local role pid started command qr count=0
    if [ -n "$DEPLOY_HANDOFF_FD" ]; then exec {DEPLOY_HANDOFF_FD}>&-; DEPLOY_HANDOFF_FD=''; fi
    while deploy_state_same_process "$owner" "$owner_started" "$owner_command"; do
      if ! deploy_state_same_process "$parent" "$parent_started" "$parent_command"; then
        kill -HUP "$owner" 2>/dev/null || true
        break
      fi
      sleep 0.5
    done
    while deploy_state_same_process "$owner" "$owner_started" "$owner_command" && [ "$count" -lt 100 ]; do sleep 0.1; count=$((count + 1)); done
    if deploy_state_same_process "$owner" "$owner_started" "$owner_command"; then deploy_state_stop_identity "$owner" "$owner_started" "$owner_command" || exit 1; fi
    [ "$(cat "$DEPLOY_OPERATION_LOCK/owner" 2>/dev/null)" = "$owner" ] || exit 0
    cleanup_dependency_commands
    while IFS=$'\t' read -r role pid started command; do
      case "$role" in backend|tunnel|menu) deploy_state_stop_identity "$pid" "$started" "$command" || exit 1;; esac
    done < "$DEPLOY_STATE_DIR/processes.tsv"
    if [ -x "$RUN_DIR/qr-access" ]; then
      for qr in "$RUN_DIR"/access-qr-*(N/); do "$RUN_DIR/qr-access" --expire --output-dir "$qr" >> "$LOG_FILE" 2>&1 || true; done
    fi
    cleanup_lan_private_keys
    GUARDIAN_CONTEXT=1
    deploy_state_finish
  ) </dev/null >> "$LOG_FILE" 2>&1 &
  GUARDIAN_PID=$!
  deploy_state_process guardian "$GUARDIAN_PID"
}
# 已完成交接后，建立或核验首轮私有原点清单。
deploy_state_initialize() {
  local existed="$1" data key storage=postgres value
  RUNTIME_ROOT="$(deploy_state_path "$RUNTIME_ROOT")" || fail '运行目录无效。'
  ENV_ROOT="$(deploy_state_path "$ENV_ROOT")" || fail '机器环境目录无效。'
  RUN_DIR="$(deploy_state_path "$RUN_DIR")" || fail '部署会话目录无效。'
  DEPLOY_STATE_DIR="$RUNTIME_ROOT/deploy-state"
  DEPLOY_OPERATION_LOCK="$RUNTIME_ROOT/.deployment-operation.lock"
  mkdir "$DEPLOY_OPERATION_LOCK" 2>/dev/null || fail '部署／反部署正在运行；先结束原运行终端，不删除操作锁。'
  DEPLOY_LOCK_HELD=1
  printf '%s\n' "$$" > "$DEPLOY_OPERATION_LOCK/owner"
  printf 'deployment\t%s\t%s\t%s\n' "$$" "$(LC_ALL=C ps -p $$ -o lstart= | sed 's/^ *//')" "$(LC_ALL=C ps -p $$ -o command=)" > "$DEPLOY_OPERATION_LOCK/identity.tsv" || fail '无法保存操作锁身份。'
  PROJECT_ENV_DIR="$(deploy_project_cache)"
  [ "$PROJECT_ENV_DIR" = "$(deploy_state_path "$PROJECT_ENV_DIR")" ] || fail '专属环境祖先含软链接，拒绝写入。'
  data="$(deploy_state_path "${WB_DATA_DIR:-$RUNTIME_ROOT/data}")" || fail '数据目录无效。'
  key="$(deploy_state_path "${WB_KEY_FILE:-$(dirname "$data")/keys/storage.key}")" || fail '密钥路径无效。'
  for value in "$PROJECT_DIR" "$RUNTIME_ROOT" "$ENV_ROOT" "$data" "$key" "$WB_POSTGRES_DSN_FILE" "managed-by-pgx"; do
    case "$value" in *$'\t'*|*$'\n'*|*$'\r'*) fail '配置不能包含tab或换行。';; esac
  done
  [ ! -L "$DEPLOY_STATE_DIR" ] || fail '部署状态目录是软链接。'
  if [ -f "$DEPLOY_STATE_DIR/settings.tsv" ]; then
    [ "$(deploy_state_value schema)" = 1 ] && [ "$(deploy_state_value project_root)" = "$PROJECT_DIR" ] && [ "$(deploy_state_value env_root)" = "$ENV_ROOT" ] && [ "$(deploy_state_value data_dir)" = "$data" ] && [ "$(deploy_state_value key_file)" = "$key" ] && [ "$(deploy_state_value storage)" = "$storage" ] && [ "$(deploy_state_value db_dsn)" = "$WB_POSTGRES_DSN_FILE" ] || fail '已有部署原点与当前配置不同；先按原配置完成反部署，不覆盖旧清单。'
  else
    [ ! -e "$DEPLOY_STATE_DIR" ] || fail '部署状态残缺，保留现场并停止。'
    mkdir -p "$DEPLOY_STATE_DIR/previous" || fail '无法建立部署原点目录。'
    {
      printf 'schema\t1\nproject_root\t%s\nruntime_root\t%s\nenv_root\t%s\nproject_env\t%s\ndata_dir\t%s\nkey_file\t%s\nstorage\t%s\nbinary\t%s\ninitial_runtime\t%s\n' "$PROJECT_DIR" "$RUNTIME_ROOT" "$ENV_ROOT" "$PROJECT_ENV_DIR" "$data" "$key" "$storage" "$RUNTIME_ROOT/workbench" "$existed"
      local root_path state_name
      for state_name in env projects repair; do
        case "$state_name" in env) root_path="$ENV_ROOT";; projects) root_path="$ENV_ROOT/Projects";; repair) root_path="$ENV_ROOT/Projects/RepairWorkbench";; esac
        if [ -e "$root_path" ]; then printf '%s_was\texisting\n' "$state_name"; else printf '%s_was\tabsent\n' "$state_name"; fi
      done
      printf 'db_dsn\t%s\ndb_tls\t%s\n' "$WB_POSTGRES_DSN_FILE" "managed-by-pgx"
    } > "$DEPLOY_STATE_DIR/settings.tsv" || fail '无法保存私有部署配置。'
    : > "$DEPLOY_STATE_DIR/artifacts.tsv"; : > "$DEPLOY_STATE_DIR/processes.tsv"
    : > "$DEPLOY_STATE_DIR/missing-parents.tsv"
    deploy_state_missing_parents
  fi
  deploy_state_track tree "$PROJECT_ENV_DIR"
  deploy_state_track file "$RUNTIME_ROOT/workbench"
  printf 'session\t%s\tabsent\t-\t-\n' "$RUN_DIR" >> "$DEPLOY_STATE_DIR/artifacts.tsv"
  deploy_state_process supervisor "$$"
}
# 主会话退出后封存目录状态并释放自己持有的操作锁。
deploy_state_finish() {
  { [ "${ZSH_SUBSHELL:-0}" = 0 ] && [ "${BASH_SUBSHELL:-0}" = 0 ]; } || [ "${GUARDIAN_CONTEXT:-0}" = 1 ] || return 0
  if [ "$DEPLOY_LOCK_HELD" = 1 ]; then
    local session_path resource_kind before backup signature
    while IFS=$'\t' read -r resource_kind session_path before backup signature; do
      case "$resource_kind:$session_path" in
        session:*|"tree:$RUNTIME_ROOT/local-https-ca")
          deploy_state_seal "$session_path" || printf '%s\n' '会话或调试 CA 无法封存；反部署保留现场。' >&2;;
      esac
    done < "$DEPLOY_STATE_DIR/artifacts.tsv"
    deploy_state_seal "$PROJECT_ENV_DIR" || printf '%s\n' '无法封存依赖指纹；反部署将保留冲突对象。' >&2
    if [ "$(cat "$DEPLOY_OPERATION_LOCK/owner" 2>/dev/null)" = "${DEPLOY_OWNER_PID:-$$}" ]; then
      [ ! -f "$DEPLOY_OPERATION_LOCK/identity.tsv" ] || rm -- "$DEPLOY_OPERATION_LOCK/identity.tsv"
      rm "$DEPLOY_OPERATION_LOCK/owner" && rmdir "$DEPLOY_OPERATION_LOCK" || true
    fi
    DEPLOY_LOCK_HELD=0
  fi
}

open_deployment_website() {
  [[ -z "${SSH_CONNECTION:-}" && "$(/usr/bin/stat -f %u /dev/console)" == "$EUID" ]] || return 0
  local url="${1:-$(loopback_url)}/website/" http_code
  [[ "$url" = https://* ]] || return 0
  if [ -n "${1:-}" ]; then
    open "$url" 2>> "$LOG_FILE" || log_message '1;31' "未能打开项目官网，请复制：$url"
    return 0
  fi
  # 服务就绪使用实例 CA；自动打开还须通过部署机的默认信任链。
  if ! http_code="$(unset CURL_CA_BUNDLE SSL_CERT_FILE SSL_CERT_DIR
    /usr/bin/curl --disable --proto '=https' --noproxy '*' --fail --silent --show-error \
      --connect-timeout 2 --max-time 5 --output /dev/null --write-out '%{http_code}' "$url" 2>> "$LOG_FILE")" ||
     [ "$http_code" != 200 ]; then
    log_message '1;31' "浏览器信任尚未验证；首次访问请核对上方调试 CA 指纹，按浏览器说明信任后，从菜单打开：$url"
    return 0
  fi
  open "$url" 2>> "$LOG_FILE" || log_message '1;31' "未能打开项目官网，请复制：$url"
}

# 编排正常交互、机器环境工具准备、构建和受控生命周期。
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

# 构建所需的 Go 源码只写入本轮已有的独立工作目录。
jobs_deploy_sources() (
  umask 077
  [ -d "$1" ] && [ ! -L "$1" ] || return 1
  mkdir "$1/resolver-src" "$1/qr-src" || return 1
  jobs_deploy_tool_lock > "$1/bootstrap.tsv" || return 1
  cat > "$1/resolver-src/go.mod" <<'JOBS_SOURCE_0' || return 1
module jobs.local/deployversions

go 1.24.0
JOBS_SOURCE_0
  cat > "$1/resolver-src/main.go" <<'JOBS_SOURCE_1' || return 1
// Jobs · 只读解析官方稳定版本与资产摘要；安装和生命周期留在各平台入口。
package main

import (
	"bytes"
	"context"
	"crypto/x509"
	"encoding/csv"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"regexp"
	"strconv"
	"strings"
	"time"
)

const (
	goMetadataURL = "https://go.dev/dl/?mode=json"
	metadataLimit = 8 * 1024 * 1024
	queryTimeout  = 15 * time.Second
)

var (
	versionPattern    = regexp.MustCompile(`^(?:go|v)?(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(?:\.(0|[1-9][0-9]*))?$`)
	shaPattern        = regexp.MustCompile(`^[0-9a-fA-F]{64}$`)
	manifestHeader    = []string{"tool", "os", "arch", "version", "filename", "sha256", "url", "kind"}
	errSourceRedirect = errors.New("官方元数据接口重定向，拒绝切换来源")
)

type retryableMetadataError struct{ err error }

func (e retryableMetadataError) Error() string { return e.err.Error() }
func (e retryableMetadataError) Unwrap() error { return e.err }

type releaseRecord struct {
	Tool, OS, Arch, Version, Filename, SHA256, URL, Kind string
}

func (r releaseRecord) fields() []string {
	return []string{r.Tool, r.OS, r.Arch, r.Version, r.Filename, r.SHA256, r.URL, r.Kind}
}

func unsupported(tool, platform, arch, version string) releaseRecord {
	return releaseRecord{tool, platform, arch, version, "-", "-", "-", "unsupported"}
}

func parseVersion(value string) ([3]uint64, error) {
	var result [3]uint64
	match := versionPattern.FindStringSubmatch(value)
	if match == nil {
		return result, errors.New("版本须为正式数字版本，例如 1.27.4、v0.75.0；不接受预发布或附加文字")
	}
	for i := range result {
		if match[i+1] == "" {
			continue
		}
		n, err := strconv.ParseUint(match[i+1], 10, 32)
		if err != nil {
			return result, errors.New("版本数字超出范围")
		}
		result[i] = n
	}
	return result, nil
}

func compareVersion(left, right string) (int, error) {
	a, err := parseVersion(left)
	if err != nil {
		return 0, err
	}
	b, err := parseVersion(right)
	if err != nil {
		return 0, err
	}
	for i := range a {
		if a[i] < b[i] {
			return -1, nil
		}
		if a[i] > b[i] {
			return 1, nil
		}
	}
	return 0, nil
}

func officialClient() *http.Client {
	transport := http.DefaultTransport.(*http.Transport).Clone()
	transport.DialContext = (&net.Dialer{Timeout: 5 * time.Second, KeepAlive: 30 * time.Second}).DialContext
	transport.TLSHandshakeTimeout = 5 * time.Second
	transport.ResponseHeaderTimeout = 8 * time.Second
	return &http.Client{
		Timeout:   queryTimeout,
		Transport: transport,
		CheckRedirect: func(_ *http.Request, _ []*http.Request) error {
			return errSourceRedirect
		},
	}
}

type versionResolver struct{ client *http.Client }

func (v versionResolver) readJSON(ctx context.Context, endpoint string, target any) error {
	request, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return err
	}
	request.Header.Set("User-Agent", "JobsDeployVersionResolver/1")
	request.Header.Set("Accept", "application/json")
	if strings.HasPrefix(endpoint, "https://api.github.com/") {
		request.Header.Set("Accept", "application/vnd.github+json")
		request.Header.Set("X-GitHub-Api-Version", "2022-11-28")
	}
	response, err := v.client.Do(request)
	if err != nil {
		var unknown x509.UnknownAuthorityError
		var invalid x509.CertificateInvalidError
		var hostname x509.HostnameError
		if errors.Is(err, errSourceRedirect) || errors.As(err, &unknown) || errors.As(err, &invalid) || errors.As(err, &hostname) {
			return fmt.Errorf("官方元数据来源或证书校验失败: %w", err)
		}
		return retryableMetadataError{fmt.Errorf("查询官方版本元数据暂时失败: %w", err)}
	}
	defer response.Body.Close()
	if response.StatusCode != http.StatusOK {
		err := fmt.Errorf("官方版本元数据返回 HTTP %d", response.StatusCode)
		if response.StatusCode == 429 || response.StatusCode >= 500 && response.StatusCode <= 599 || response.StatusCode == 403 && strings.HasPrefix(endpoint, "https://api.github.com/") && response.Header.Get("X-RateLimit-Remaining") == "0" {
			return retryableMetadataError{err}
		}
		return err
	}
	raw, err := io.ReadAll(io.LimitReader(response.Body, metadataLimit+1))
	if err != nil {
		return retryableMetadataError{fmt.Errorf("读取官方元数据暂时失败: %w", err)}
	}
	if len(raw) > metadataLimit {
		return errors.New("官方版本元数据超出大小限制")
	}
	decoder := json.NewDecoder(bytes.NewReader(raw))
	if err := decoder.Decode(target); err != nil {
		return errors.New("官方版本元数据不是有效 JSON")
	}
	var trailing any
	if err := decoder.Decode(&trailing); err != io.EOF {
		return errors.New("官方版本元数据含额外内容")
	}
	return nil
}

type goRelease struct {
	Version string `json:"version"`
	Stable  bool   `json:"stable"`
	Files   []struct {
		Filename string `json:"filename"`
		OS       string `json:"os"`
		Arch     string `json:"arch"`
		Version  string `json:"version"`
		SHA256   string `json:"sha256"`
		Kind     string `json:"kind"`
	} `json:"files"`
}

func (v versionResolver) resolveGo(ctx context.Context, platform, arch, minimum string) (releaseRecord, error) {
	var releases []goRelease
	if err := v.readJSON(ctx, goMetadataURL, &releases); err != nil {
		return releaseRecord{}, err
	}
	var latest *goRelease
	for i := range releases {
		candidate := &releases[i]
		if !candidate.Stable {
			continue
		}
		if !strings.HasPrefix(candidate.Version, "go") {
			return releaseRecord{}, errors.New("Go 正式版本缺少 go 前缀")
		}
		if _, err := parseVersion(candidate.Version); err != nil {
			return releaseRecord{}, fmt.Errorf("Go 正式版本标记无效: %w", err)
		}
		if latest == nil {
			latest = candidate
			continue
		}
		order, _ := compareVersion(candidate.Version, latest.Version)
		if order > 0 {
			latest = candidate
		} else if order == 0 {
			return releaseRecord{}, errors.New("Go 官方元数据含重复正式版本")
		}
	}
	if latest == nil {
		return releaseRecord{}, errors.New("Go 官方元数据没有正式稳定版")
	}
	version := strings.TrimPrefix(latest.Version, "go")
	if minimum != "" {
		order, err := compareVersion(version, minimum)
		if err != nil {
			return releaseRecord{}, err
		}
		if order < 0 {
			return releaseRecord{}, fmt.Errorf("最新 Go %s 低于项目要求 %s", version, minimum)
		}
	}
	result := unsupported("go", platform, arch, version)
	extension, kind := ".tar.gz", "tar.gz"
	if platform == "windows" {
		extension, kind = ".zip", "zip"
	}
	expected := "go" + version + "." + platform + "-" + arch + extension
	found := false
	for _, file := range latest.Files {
		if file.OS != platform || file.Arch != arch || file.Kind != "archive" {
			continue
		}
		if found || file.Filename != expected || file.Version != latest.Version || !shaPattern.MatchString(file.SHA256) {
			return releaseRecord{}, errors.New("Go 目标归档名称、版本或 SHA256 不符合官方合同")
		}
		found = true
		result = releaseRecord{"go", platform, arch, version, expected, strings.ToLower(file.SHA256), "https://go.dev/dl/" + expected, kind}
	}
	return result, nil
}

type githubRelease struct {
	Tag        string `json:"tag_name"`
	Draft      bool   `json:"draft"`
	Prerelease bool   `json:"prerelease"`
	Assets     []struct {
		Name   string `json:"name"`
		URL    string `json:"browser_download_url"`
		Digest string `json:"digest"`
	} `json:"assets"`
}

func githubTarget(tool, platform, arch, version string) (repo, tag, name, kind string) {
	if tool == "fzf" {
		extension := ".tar.gz"
		kind = "tar.gz"
		if platform == "windows" {
			extension, kind = ".zip", "zip"
		}
		return "junegunn/fzf", "v" + version, "fzf-" + version + "-" + platform + "_" + arch + extension, kind
	}
	name, kind = "cloudflared-"+platform+"-"+arch, "binary"
	if platform == "darwin" {
		name, kind = name+".tgz", "tar.gz"
	} else if platform == "windows" {
		name += ".exe"
	}
	return "cloudflare/cloudflared", version, name, kind
}

func (v versionResolver) resolveGitHub(ctx context.Context, tool, platform, arch, lockPath string) (releaseRecord, error) {
	repo, _, _, _ := githubTarget(tool, platform, arch, "0.0.0")
	var release githubRelease
	if err := v.readJSON(ctx, "https://api.github.com/repos/"+repo+"/releases/latest", &release); err != nil {
		return releaseRecord{}, err
	}
	if release.Draft || release.Prerelease {
		return releaseRecord{}, errors.New("GitHub latest 不是正式稳定发布")
	}
	version := release.Tag
	if tool == "fzf" {
		if !strings.HasPrefix(version, "v") {
			return releaseRecord{}, errors.New("fzf 正式版本标记须以 v 开头")
		}
		version = strings.TrimPrefix(version, "v")
	}
	if _, err := parseVersion(version); err != nil || strings.HasPrefix(version, "go") || strings.HasPrefix(version, "v") || strings.Count(version, ".") != 2 {
		return releaseRecord{}, errors.New("GitHub 正式版本标记不是三段数字版本")
	}
	_, tag, name, kind := githubTarget(tool, platform, arch, version)
	expectedURL := "https://github.com/" + repo + "/releases/download/" + tag + "/" + name
	result := unsupported(tool, platform, arch, version)
	found := false
	for _, asset := range release.Assets {
		if asset.Name != name {
			continue
		}
		if found || asset.URL != expectedURL {
			return releaseRecord{}, errors.New("GitHub 目标资产重复或下载地址不符合官方合同")
		}
		found = true
		result = releaseRecord{tool, platform, arch, version, name, "", expectedURL, kind}
		if asset.Digest == "" {
			digest, err := lockedDigest(lockPath, result)
			if err != nil {
				return releaseRecord{}, err
			}
			result.SHA256 = digest
		} else {
			if !strings.HasPrefix(asset.Digest, "sha256:") || !shaPattern.MatchString(strings.TrimPrefix(asset.Digest, "sha256:")) {
				return releaseRecord{}, errors.New("GitHub 目标资产没有有效 SHA256 digest")
			}
			result.SHA256 = strings.ToLower(strings.TrimPrefix(asset.Digest, "sha256:"))
		}
	}
	return result, nil
}

// 旧锁只能补同一最新发布、平台及资产的缺失摘要，不能回退版本。
func lockedDigest(path string, expected releaseRecord) (string, error) {
	if path == "" {
		return "", errors.New("最新官方资产缺少 digest，且未提供可精确匹配的受控锁清单")
	}
	file, err := os.Open(path)
	if err != nil {
		return "", fmt.Errorf("读取受控锁清单失败: %w", err)
	}
	defer file.Close()
	raw, err := io.ReadAll(io.LimitReader(file, 1024*1024+1))
	if err != nil || len(raw) > 1024*1024 {
		return "", errors.New("受控锁清单不可读或超出大小限制")
	}
	reader := csv.NewReader(bytes.NewReader(raw))
	reader.Comma = '\t'
	reader.FieldsPerRecord = 8
	header, err := reader.Read()
	if err != nil || strings.Join(header, "\t") != strings.Join(manifestHeader, "\t") {
		return "", errors.New("受控锁清单表头无效")
	}
	digest := ""
	for {
		fields, err := reader.Read()
		if err == io.EOF {
			break
		}
		if err != nil {
			return "", errors.New("受控锁清单 TSV 格式无效")
		}
		if fields[0] != expected.Tool || fields[1] != expected.OS || fields[2] != expected.Arch || fields[3] != expected.Version || fields[4] != expected.Filename || fields[6] != expected.URL || fields[7] != expected.Kind {
			continue
		}
		if digest != "" || !shaPattern.MatchString(fields[5]) {
			return "", errors.New("受控锁清单摘要无效或目标条目重复")
		}
		digest = strings.ToLower(fields[5])
	}
	if digest == "" {
		return "", errors.New("最新官方资产缺少 digest，受控锁清单没有同版本、平台、文件及URL的摘要")
	}
	return digest, nil
}

func run(args []string, out, errOut io.Writer, client *http.Client) int {
	flags := flag.NewFlagSet("deploy-versions", flag.ContinueOnError)
	flags.SetOutput(errOut)
	tool := flags.String("tool", "", "go、fzf 或 cloudflared")
	platform := flags.String("os", "", "darwin、linux、windows 或 freebsd")
	arch := flags.String("arch", "", "amd64 或 arm64")
	minimum := flags.String("minimum-go", "", "项目最低 Go 正式版本")
	lockPath := flags.String("locked-manifest", "", "仅补同版本资产缺失摘要的受控 TSV")
	installed := flags.String("compare", "", "比较已安装正式版本")
	latest := flags.String("at-least", "", "比较要求的正式版本")
	moduleReport := flags.Bool("module-report", false, "只读检查临时模块副本的可用更新")
	upgradeReport := flags.Bool("upgrade-module-report", false, "按报告更新和回归后端，发布源码模块锁")
	updateReport := flags.String("update-report", "", "本轮模块更新 TSV")
	tests := flags.String("external-tests", "", "后端外置 Go 回归目录")

	goBin := flags.String("go-bin", "", "调用方已验证的Go SDK绝对路径")
	moduleDir := flags.String("module-dir", "", "源码Go模块目录")
	modfile := flags.String("modfile", "", "模块外运行目录中的临时.mod副本")
	reportSeconds := flags.Int("timeout-seconds", 30, "只读模块检查时限，1—300秒")
	failure := func(err error) int {
		fmt.Fprintln(errOut, err)
		var retry retryableMetadataError
		if errors.As(err, &retry) {
			return 75
		}
		return 2
	}
	if err := flags.Parse(args); err != nil {
		return 2
	}
	if flags.NArg() != 0 {
		return failure(errors.New("不接受位置参数"))
	}
	if *upgradeReport {
		if *moduleReport || *goBin == "" || *moduleDir == "" || *modfile == "" || *updateReport == "" || *tests == "" ||
			*tool != "" || *platform != "" || *arch != "" || *minimum != "" || *lockPath != "" || *installed != "" || *latest != "" {
			return failure(errors.New("模块更新参数不完整或互相冲突"))
		}
		if err := upgradeModuleReport(*goBin, *moduleDir, *modfile, *updateReport, *tests, out, errOut); err != nil {
			return failure(err)
		}
		fmt.Fprintln(out, "后端依赖已写入源码 go.mod 与 go.sum。")
		return 0
	}
	if *updateReport != "" || *tests != "" {
		return failure(errors.New("更新报告和测试路径须与 upgrade-module-report 一起使用"))
	}
	if *moduleReport {
		if *goBin == "" || *moduleDir == "" || *modfile == "" || *tool != "" || *platform != "" || *arch != "" || *minimum != "" || *lockPath != "" || *installed != "" || *latest != "" {
			return failure(errors.New("module-report仅接受go-bin、module-dir、modfile及timeout-seconds"))
		}
		return runModuleReport(*goBin, *moduleDir, *modfile, *reportSeconds, out, errOut)
	}
	reportFlags := false
	flags.Visit(func(f *flag.Flag) {
		if f.Name == "go-bin" || f.Name == "module-dir" || f.Name == "modfile" || f.Name == "timeout-seconds" {
			reportFlags = true
		}
	})
	if reportFlags {
		return failure(errors.New("报告参数须与module-report模式一起使用"))
	}
	if *installed != "" || *latest != "" {
		if *installed == "" || *latest == "" || *tool != "" || *platform != "" || *arch != "" || *minimum != "" || *lockPath != "" {
			return failure(errors.New("比较模式仅接受 --compare 与 --at-least"))
		}
		order, err := compareVersion(*installed, *latest)
		if err != nil {
			return failure(err)
		}
		if order >= 0 {
			fmt.Fprintln(out, "1")
		} else {
			fmt.Fprintln(out, "0")
			return 1
		}
		return 0
	}
	if *tool != "go" && *tool != "fzf" && *tool != "cloudflared" {
		return failure(errors.New("请选择受支持的 tool"))
	}
	if *platform != "darwin" && *platform != "linux" && *platform != "windows" && *platform != "freebsd" {
		return failure(errors.New("请选择受支持的 os"))
	}
	if *arch != "amd64" && *arch != "arm64" {
		return failure(errors.New("请选择受支持的 arch"))
	}
	if *minimum != "" {
		if *tool != "go" {
			return failure(errors.New("minimum-go 仅适用于 Go 查询"))
		}
		if _, err := parseVersion(*minimum); err != nil {
			return failure(err)
		}
	}
	if client == nil {
		client = officialClient()
	}
	ctx, cancel := context.WithTimeout(context.Background(), queryTimeout)
	defer cancel()
	resolver := versionResolver{client: client}
	var record releaseRecord
	var err error
	if *tool == "go" {
		record, err = resolver.resolveGo(ctx, *platform, *arch, *minimum)
	} else {
		record, err = resolver.resolveGitHub(ctx, *tool, *platform, *arch, *lockPath)
	}
	if err != nil {
		return failure(err)
	}
	fmt.Fprintln(out, strings.Join(record.fields(), "\t"))
	return 0
}

func main() { os.Exit(run(os.Args[1:], os.Stdout, os.Stderr, nil)) }
JOBS_SOURCE_1
  cat > "$1/resolver-src/module_report.go" <<'JOBS_SOURCE_2' || return 1
package main

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"syscall"
	"time"
)

const reportOutputLimit = 4 * 1024 * 1024

var reportField = regexp.MustCompile(`^[A-Za-z0-9][A-Za-z0-9._~+/-]*$`)

type sourceSnapshot struct {
	path   string
	info   os.FileInfo
	hash   [32]byte
	exists bool
}

func snapshotFile(path string, required bool) (sourceSnapshot, error) {
	result := sourceSnapshot{path: path}
	info, err := os.Lstat(path)
	if os.IsNotExist(err) && !required {
		return result, nil
	}
	if err != nil || !info.Mode().IsRegular() {
		return result, errors.New("模块清单必须是可读普通文件，不能是符号链接")
	}
	raw, err := os.ReadFile(path)
	if err != nil {
		return result, errors.New("无法读取模块清单")
	}
	result.info, result.hash, result.exists = info, sha256.Sum256(raw), true
	return result, nil
}
func unchanged(before sourceSnapshot) bool {
	after, err := snapshotFile(before.path, before.exists)
	return err == nil && before.exists == after.exists && before.hash == after.hash && (!before.exists || os.SameFile(before.info, after.info))
}
func withinDirectory(root, path string) bool {
	relative, err := filepath.Rel(root, path)
	return err == nil && (relative == "." || relative != ".." && !strings.HasPrefix(relative, ".."+string(filepath.Separator)) && !filepath.IsAbs(relative))
}
func validateReportPaths(goBin, moduleDir, modfile string) (string, string, string, []sourceSnapshot, error) {
	if !filepath.IsAbs(goBin) {
		return "", "", "", nil, errors.New("go-bin须为已验证SDK的绝对可执行路径")
	}
	sdk, err := filepath.EvalSymlinks(goBin)
	if err != nil {
		return "", "", "", nil, errors.New("Go SDK路径不可用")
	}
	info, err := os.Stat(sdk)
	if err != nil || !info.Mode().IsRegular() {
		return "", "", "", nil, errors.New("Go SDK必须为普通可执行文件")
	}
	module, err := filepath.Abs(moduleDir)
	if err != nil {
		return "", "", "", nil, errors.New("模块路径无效")
	}
	module, err = filepath.EvalSymlinks(module)
	if err != nil {
		return "", "", "", nil, errors.New("模块目录不存在")
	}
	info, err = os.Stat(module)
	if err != nil || !info.IsDir() {
		return "", "", "", nil, errors.New("模块目录不存在")
	}
	sourceMod, err := snapshotFile(filepath.Join(module, "go.mod"), true)
	if err != nil {
		return "", "", "", nil, err
	}
	sourceSum, err := snapshotFile(filepath.Join(module, "go.sum"), false)
	if err != nil {
		return "", "", "", nil, err
	}
	temporary, err := filepath.Abs(modfile)
	if err != nil || filepath.Ext(temporary) != ".mod" || filepath.Base(temporary) == "go.mod" {
		return "", "", "", nil, errors.New("modfile须为模块外运行目录中的临时.mod副本")
	}
	tempMod, err := snapshotFile(temporary, true)
	if err != nil {
		return "", "", "", nil, err
	}
	canonical, err := filepath.EvalSymlinks(temporary)
	if err != nil || withinDirectory(module, canonical) {
		return "", "", "", nil, errors.New("临时modfile不能位于源码模块内")
	}
	sumPath := strings.TrimSuffix(temporary, ".mod") + ".sum"
	tempSum, err := snapshotFile(sumPath, sourceSum.exists)
	if err != nil {
		return "", "", "", nil, err
	}
	if tempSum.exists {
		sumCanonical, err := filepath.EvalSymlinks(sumPath)
		if err != nil || withinDirectory(module, sumCanonical) {
			return "", "", "", nil, errors.New("临时sum不能指向源码模块")
		}
	}
	if tempMod.hash != sourceMod.hash || sourceSum.exists != tempSum.exists || sourceSum.hash != tempSum.hash {
		return "", "", "", nil, errors.New("临时modfile及sum须为当前源码清单的完整副本")
	}
	for _, temp := range []sourceSnapshot{tempMod, tempSum} {
		for _, source := range []sourceSnapshot{sourceMod, sourceSum} {
			if temp.exists && source.exists && os.SameFile(temp.info, source.info) {
				return "", "", "", nil, errors.New("临时模块副本不能与源码清单共用文件或硬链接")
			}
		}
	}
	return sdk, module, temporary, []sourceSnapshot{sourceMod, sourceSum}, nil
}

type limitedReportBuffer struct {
	bytes.Buffer
	overflow bool
}

func (b *limitedReportBuffer) Write(value []byte) (int, error) {
	if b.Len()+len(value) > reportOutputLimit {
		b.overflow = true
		return 0, errors.New("module report output limit")
	}
	return b.Buffer.Write(value)
}
func reportEnvironment() []string {
	result := []string{}
	for _, entry := range os.Environ() {
		key, _, _ := strings.Cut(entry, "=")
		if !strings.EqualFold(key, "GOWORK") && !strings.EqualFold(key, "GOTOOLCHAIN") {
			result = append(result, entry)
		}
	}
	return append(result, "GOWORK=off", "GOTOOLCHAIN=local")
}
func executeModuleReport(ctx context.Context, sdk, module, modfile string) ([]byte, error) {
	cmd := exec.Command(sdk, "list", "-m", "-u", "-json", "-mod=readonly", "-modfile="+modfile, "all")
	cmd.Dir = module
	cmd.Env = reportEnvironment()
	cmd.WaitDelay = time.Second
	var output, stderr limitedReportBuffer
	cmd.Stdout = &output
	cmd.Stderr = &stderr
	scope, err := newProcessScope(cmd)
	if err != nil {
		return nil, err
	}
	defer scope.close()
	if err = cmd.Start(); err != nil {
		return nil, errors.New("依赖检查未完成：无法启动已验证Go SDK")
	}
	if err = scope.attach(cmd); err != nil {
		_ = scope.kill(cmd)
		_ = cmd.Process.Kill()
		_ = cmd.Wait()
		return nil, err
	}
	done := make(chan error, 1)
	go func() { done <- cmd.Wait() }()
	select {
	case err = <-done:
		if cleanupErr := scope.kill(cmd); cleanupErr != nil {
			return nil, cleanupErr
		}
		if err != nil || output.overflow || stderr.overflow {
			return nil, errors.New("依赖检查未完成：Go查询失败或输出超限；未修改已确认版本")
		}
	case <-ctx.Done():
		if err = scope.kill(cmd); err != nil {
			_ = cmd.Process.Kill()
			return nil, err
		}
		select {
		case <-done:
		case <-time.After(2 * time.Second):
			return nil, errors.New("依赖检查超时；子进程回收仍未完成")
		}
		if errors.Is(ctx.Err(), context.Canceled) {
			return nil, errors.New("依赖检查已中止：已停止本次Go及其子进程")
		}
		return nil, errors.New("依赖检查未完成：达到本次时限，已停止本次Go及其子进程")
	}
	return output.Bytes(), nil
}
func formatModuleReport(raw []byte) (string, error) {
	decoder := json.NewDecoder(bytes.NewReader(raw))
	rows := map[string]string{}
	count := 0
	for {
		var item struct {
			Path, Version string
			Main          bool
			Update        *struct{ Path, Version string }
			Error         *struct{ Err string }
		}
		err := decoder.Decode(&item)
		if err == io.EOF {
			break
		}
		if err != nil {
			return "", errors.New("依赖检查未完成：Go报告不是有效JSON")
		}
		count++
		if item.Error != nil {
			return "", errors.New("依赖检查未完成：部分模块查询失败")
		}
		if item.Main || item.Update == nil {
			continue
		}
		if !reportField.MatchString(item.Path) || !reportField.MatchString(item.Version) || !reportField.MatchString(item.Update.Version) || item.Update.Path != "" && item.Update.Path != item.Path {
			return "", errors.New("依赖检查未完成：模块报告字段无效")
		}
		if _, exists := rows[item.Path]; exists {
			return "", errors.New("依赖检查未完成：模块报告含重复记录")
		}
		rows[item.Path] = item.Path + "\t" + item.Version + "\t" + item.Update.Version + "\n"
	}
	if count == 0 {
		return "", errors.New("依赖检查未完成：Go未返回模块报告")
	}
	paths := make([]string, 0, len(rows))
	for path := range rows {
		paths = append(paths, path)
	}
	sort.Strings(paths)
	var result strings.Builder
	for _, path := range paths {
		result.WriteString(rows[path])
	}
	return result.String(), nil
}
func runModuleReport(goBin, moduleDir, modfile string, seconds int, out, stderr io.Writer) int {
	fail := func(message string, code int) int { fmt.Fprintln(stderr, message); return code }
	if seconds < 1 || seconds > 300 {
		return fail("报告时限须为1—300秒", 2)
	}
	sdk, module, temporary, snapshots, err := validateReportPaths(goBin, moduleDir, modfile)
	if err != nil {
		return fail(err.Error(), 2)
	}
	signalContext, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	ctx, cancel := context.WithTimeout(signalContext, time.Duration(seconds)*time.Second)
	defer cancel()
	raw, queryErr := executeModuleReport(ctx, sdk, module, temporary)
	for _, before := range snapshots {
		if !unchanged(before) {
			return fail("依赖检查未完成：源码mod/sum已变化，请核对；未自动恢复或提交", 2)
		}
	}
	if queryErr != nil {
		return fail(queryErr.Error(), 3)
	}
	report, err := formatModuleReport(raw)
	if err != nil {
		return fail(err.Error(), 3)
	}
	fmt.Fprint(out, report)
	return 0
}
JOBS_SOURCE_2
  cat > "$1/resolver-src/module_update.go" <<'JOBS_SOURCE_3' || return 1
// Created by Jobs on 2026年12月12日，星期六.
package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"time"
)

var updateVersion = regexp.MustCompile(`^v[0-9][A-Za-z0-9.+-]*$`)

func moduleUpdateEnvironment() []string {
	var env []string
	for _, entry := range reportEnvironment() {
		name, _, _ := strings.Cut(entry, "=")
		if !strings.EqualFold(name, "GOFLAGS") && !strings.EqualFold(name, "GOROOT") && !strings.EqualFold(name, "GOTELEMETRY") && !strings.HasPrefix(strings.ToUpper(name), "WB_TEST_") {
			env = append(env, entry)
		}
	}
	return append(env, "GOFLAGS=-buildvcs=false", "GOTELEMETRY=off")
}

func moduleUpdateTargets(path string) ([]string, map[string]string, error) {
	raw, err := os.ReadFile(path)
	if err != nil || len(raw) == 0 || len(raw) > reportOutputLimit {
		return nil, nil, errors.New("无法读取非空的业务依赖更新报告")
	}
	var args []string
	wanted := make(map[string]string)
	for _, line := range strings.Split(strings.TrimSpace(string(raw)), "\n") {
		row := strings.Split(strings.TrimSuffix(line, "\r"), "\t")
		if len(row) != 3 || !reportField.MatchString(row[0]) || !updateVersion.MatchString(row[1]) || !updateVersion.MatchString(row[2]) || wanted[row[0]] != "" {
			return nil, nil, errors.New("业务依赖更新报告行无效")
		}
		wanted[row[0]] = row[2]
		args = append(args, row[0]+"@"+row[2])
	}
	return args, wanted, nil
}

func moduleZipProgress(cache string, wanted map[string]string) (int, int64) {
	var ready int
	var transferred int64
	for module, version := range wanted {
		escaped := strings.Builder{}
		for _, ch := range module + "/@v/" + version {
			if ch >= 'A' && ch <= 'Z' {
				escaped.WriteByte('!')
				ch += 'a' - 'A'
			}
			escaped.WriteRune(ch)
		}
		path := filepath.Join(cache, "cache", "download", filepath.FromSlash(escaped.String())+".zip")
		if _, err := os.Stat(path + "hash"); err == nil {
			if file, err := os.Stat(path); err == nil && file.Size() > 0 {
				ready++
				continue
			}
		}
		parts, _ := filepath.Glob(path + "*.tmp")
		for _, partial := range parts {
			if file, err := os.Stat(partial); err == nil && file.Mode().IsRegular() {
				transferred += file.Size()
			}
		}
	}
	return ready, transferred
}

func runModuleDownload(cmd *exec.Cmd, wanted map[string]string, progress io.Writer) error {
	probe := exec.Command(cmd.Path, "env", "GOMODCACHE")
	probe.Dir, probe.Env = cmd.Dir, cmd.Env
	cache, err := probe.Output()
	cacheDir := strings.TrimSpace(string(cache))
	if err != nil || !filepath.IsAbs(cacheDir) {
		return cmd.Run()
	}
	if err := cmd.Start(); err != nil {
		return err
	}
	done := make(chan error, 1)
	go func() { done <- cmd.Wait() }()
	start := time.Now()
	ticker := time.NewTicker(4 * time.Second)
	defer ticker.Stop()
	for {
		select {
		case err := <-done:
			return err
		case <-ticker.C:
			ready, bytes := moduleZipProgress(cacheDir, wanted)
			fmt.Fprintf(progress, "后端依赖｜归档已缓存 %d/%d，下载中 %d 字节，已用 %d 秒\n",
				ready, len(wanted), bytes, int(time.Since(start).Seconds()))
		}
	}
}

// Repair's Go sources and regression tests live in separate project directories.
func prepareUpgradeTestOverlay(module, tests, destination string) error {
	if !filepath.IsAbs(tests) {
		return errors.New("后端测试目录须为绝对路径")
	}
	root, err := filepath.EvalSymlinks(tests)
	if err != nil {
		return err
	}
	overlay := struct{ Replace map[string]string }{Replace: make(map[string]string)}
	err = filepath.WalkDir(root, func(path string, entry fs.DirEntry, walkErr error) error {
		if walkErr != nil {
			return walkErr
		}
		if !strings.HasSuffix(entry.Name(), "_test.go") {
			return nil
		}
		if !entry.Type().IsRegular() {
			return errors.New("外置回归测试必须是普通文件")
		}
		relative, err := filepath.Rel(root, path)
		if err != nil {
			return err
		}
		virtual := filepath.Join(module, relative)
		if _, err := os.Lstat(virtual); !errors.Is(err, os.ErrNotExist) {
			return fmt.Errorf("回归测试虚拟路径已被占用：%s", relative)
		}
		overlay.Replace[virtual] = path
		return nil
	})
	if err != nil {
		return err
	}
	if len(overlay.Replace) == 0 {
		return errors.New("外置后端回归测试为空，未更新源码锁")
	}
	raw, err := json.Marshal(overlay)
	if err != nil {
		return err
	}
	return os.WriteFile(destination, raw, 0600)
}

func upgradeModuleReport(goBin, moduleDir, baseline, report, tests string, out, errOut io.Writer) error {
	sdk, source, baseline, _, err := validateReportPaths(goBin, moduleDir, baseline)
	if err != nil {
		return err
	}
	pins, wanted, err := moduleUpdateTargets(report)
	if err != nil {
		return err
	}
	dir, err := os.MkdirTemp(filepath.Dir(baseline), "module-update-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(dir)
	overlay := filepath.Join(dir, "overlay.json")
	if err := prepareUpgradeTestOverlay(source, tests, overlay); err != nil {
		return err
	}
	candidate := filepath.Join(dir, "candidate.mod")
	for _, ext := range []string{".mod", ".sum"} {
		from := strings.TrimSuffix(baseline, ".mod") + ext
		raw, err := os.ReadFile(from)
		if os.IsNotExist(err) && ext == ".sum" {
			continue
		}
		if err != nil {
			return err
		}
		if err := os.WriteFile(strings.TrimSuffix(candidate, ".mod")+ext, raw, 0600); err != nil {
			return err
		}
	}
	run := func(output io.Writer, args ...string) error {
		cmd := exec.Command(sdk, args...)
		cmd.Dir, cmd.Env, cmd.Stdout, cmd.Stderr = source, moduleUpdateEnvironment(), output, errOut
		return cmd.Run()
	}
	fmt.Fprintln(out, "按报告更新后端 Go 模块，显示归档下载和校验进度。")
	download := exec.Command(sdk, append([]string{"get", "-modfile=" + candidate}, pins...)...)
	download.Dir, download.Env = source, moduleUpdateEnvironment()
	download.Stdout, download.Stderr = errOut, errOut
	if err := runModuleDownload(download, wanted, out); err != nil {
		return err
	}
	var selected limitedReportBuffer
	if err := run(&selected, "list", "-m", "-mod=readonly", "-modfile="+candidate, "-f", "{{.Path}} {{.Version}}{{if .Replace}} replaced{{end}}", "all"); err != nil {
		return err
	}
	for _, line := range strings.Split(selected.String(), "\n") {
		row := strings.Fields(line)
		if len(row) == 2 && wanted[row[0]] == row[1] {
			delete(wanted, row[0])
		}
	}
	if len(wanted) != 0 {
		return errors.New("候选未解析到报告指定版本")
	}
	fmt.Fprintln(out, "核对候选版本通过，运行维修平台后端回归。")
	if err := run(out, "test", "-count=1", "-mod=readonly", "-modfile="+candidate, "-overlay="+overlay, "./..."); err != nil {
		return err
	}
	return publishModuleUpdate(sdk, source, baseline, candidate)
}

// Commit the pair under a single writer guard. Each rename is atomic. If the
// process is interrupted mid-commit, the retained guard carries the originals.
func publishModuleUpdate(goBin, moduleDir, baseline, candidate string) error {
	_, module, baseline, source, err := validateReportPaths(goBin, moduleDir, baseline)
	if err != nil {
		return err
	}
	candidate, err = filepath.Abs(candidate)
	if err != nil || filepath.Ext(candidate) != ".mod" || candidate == baseline {
		return errors.New("候选模块清单路径无效")
	}
	guard := filepath.Join(module, ".repair-workbench-module-update")
	if err := os.Mkdir(guard, 0700); err != nil {
		return fmt.Errorf("无法取得源码锁更新的独占目录 %s: %w", guard, err)
	}
	keepGuard := false
	defer func() {
		if !keepGuard {
			_ = os.RemoveAll(guard)
		}
	}()
	compiled := []string{candidate, strings.TrimSuffix(candidate, ".mod") + ".sum"}
	updated := make([]sourceSnapshot, len(source))
	for i, file := range source {
		next, err := snapshotFile(compiled[i], file.exists)
		if err != nil {
			return err
		}
		if !next.exists {
			continue
		}
		canonical, err := filepath.EvalSymlinks(compiled[i])
		if err != nil || withinDirectory(module, canonical) || file.exists && os.SameFile(next.info, file.info) {
			return errors.New("候选必须是模块外的普通独立文件")
		}
		if !unchanged(file) || !unchanged(next) {
			return errors.New("准备期间模块锁发生变化")
		}
		mode := os.FileMode(0644)
		if file.exists {
			mode = file.info.Mode().Perm()
			data, err := os.ReadFile(file.path)
			if err != nil {
				return err
			}
			if err := os.WriteFile(filepath.Join(guard, filepath.Base(file.path)+".old"), data, mode); err != nil {
				return err
			}
		}
		data, err := os.ReadFile(compiled[i])
		if err != nil {
			return err
		}
		newPath := filepath.Join(guard, filepath.Base(file.path)+".new")
		if err := os.WriteFile(newPath, data, mode); err != nil {
			return err
		}
		newFile, err := snapshotFile(newPath, true)
		if err != nil || newFile.hash != next.hash {
			return errors.New("候选模块锁发生变化")
		}
		updated[i] = newFile
	}
	for _, file := range source {
		if !unchanged(file) {
			return errors.New("源码依赖锁已被其他操作修改，保留现有文件")
		}
	}
	var committed []int
	for i, file := range source {
		if !updated[i].exists {
			continue
		}
		err := errors.New("源码依赖锁在发布期间发生变化")
		if unchanged(file) {
			err = os.Rename(updated[i].path, file.path)
		}
		if err == nil {
			committed = append(committed, i)
			continue
		}
		for j := len(committed) - 1; j >= 0; j-- {
			prior := committed[j]
			previous := source[prior]
			replaced := updated[prior]
			replaced.path = previous.path
			if !unchanged(replaced) {
				keepGuard = true
				continue
			}
			var restoreErr error
			if previous.exists {
				restoreErr = os.Rename(filepath.Join(guard, filepath.Base(previous.path)+".old"), previous.path)
			} else {
				restoreErr = os.Remove(previous.path)
			}
			keepGuard = keepGuard || restoreErr != nil
		}
		if keepGuard {
			return fmt.Errorf("发布未完成，恢复材料保留于 %s: %w", guard, err)
		}
		return err
	}
	return nil
}
JOBS_SOURCE_3
  cat > "$1/resolver-src/process_unix.go" <<'JOBS_SOURCE_4' || return 1
//go:build !windows

package main

import (
	"os/exec"
	"syscall"
)

type processScope struct{}

func newProcessScope(cmd *exec.Cmd) (*processScope, error) {
	cmd.SysProcAttr = &syscall.SysProcAttr{Setpgid: true}
	return &processScope{}, nil
}
func (*processScope) attach(_ *exec.Cmd) error { return nil }
func (*processScope) kill(cmd *exec.Cmd) error {
	if cmd.Process == nil {
		return nil
	}
	err := syscall.Kill(-cmd.Process.Pid, syscall.SIGKILL)
	if err == syscall.ESRCH {
		return nil
	}
	return err
}
func (*processScope) close() {}
JOBS_SOURCE_4
  cat > "$1/resolver-src/process_windows.go" <<'JOBS_SOURCE_5' || return 1
//go:build windows

package main

import (
	"errors"
	"os/exec"
	"syscall"
	"unsafe"
)

var (
	kernel32       = syscall.NewLazyDLL("kernel32.dll")
	createJob      = kernel32.NewProc("CreateJobObjectW")
	setJobInfo     = kernel32.NewProc("SetInformationJobObject")
	assignJob      = kernel32.NewProc("AssignProcessToJobObject")
	terminateJob   = kernel32.NewProc("TerminateJobObject")
	threadSnapshot = kernel32.NewProc("CreateToolhelp32Snapshot")
	threadFirst    = kernel32.NewProc("Thread32First")
	threadNext     = kernel32.NewProc("Thread32Next")
	openThread     = kernel32.NewProc("OpenThread")
	resumeThread   = kernel32.NewProc("ResumeThread")
)

type processScope struct{ job syscall.Handle }
type jobBasicLimits struct {
	ProcessTime, JobTime                 int64
	Flags                                uint32
	MinimumWorkingSet, MaximumWorkingSet uintptr
	ActiveProcesses                      uint32
	Affinity                             uintptr
	Priority, Scheduling                 uint32
}
type jobLimits struct {
	Basic                                                      jobBasicLimits
	IO                                                         [6]uint64
	ProcessMemory, JobMemory, PeakProcessMemory, PeakJobMemory uintptr
}
type threadEntry struct {
	Size, Usage, ID, Owner      uint32
	BasePriority, DeltaPriority int32
	Flags                       uint32
}

// 先以挂起态创建，再绑定独占Job；SDK不能抢在归属登记前派生进程。
func newProcessScope(cmd *exec.Cmd) (*processScope, error) {
	job, _, _ := createJob.Call(0, 0)
	if job == 0 {
		return nil, errors.New("无法创建本次依赖检查的Windows Job")
	}
	scope := &processScope{job: syscall.Handle(job)}
	limits := jobLimits{}
	limits.Basic.Flags = 0x2000 // KILL_ON_JOB_CLOSE
	ok, _, _ := setJobInfo.Call(job, 9, uintptr(unsafe.Pointer(&limits)), unsafe.Sizeof(limits))
	if ok == 0 {
		scope.close()
		return nil, errors.New("无法设置本次Windows Job回收边界")
	}
	cmd.SysProcAttr = &syscall.SysProcAttr{CreationFlags: 0x4 | 0x200} // CREATE_SUSPENDED | CREATE_NEW_PROCESS_GROUP
	return scope, nil
}
func (s *processScope) attach(cmd *exec.Cmd) error {
	handle, err := syscall.OpenProcess(0x100|0x1|0x1000, false, uint32(cmd.Process.Pid))
	if err != nil {
		return errors.New("无法核对本次Go检查进程")
	}
	defer syscall.CloseHandle(handle)
	ok, _, _ := assignJob.Call(uintptr(s.job), uintptr(handle))
	if ok == 0 {
		return errors.New("无法把本次Go检查绑定Windows Job")
	}
	snapshot, _, _ := threadSnapshot.Call(0x4, 0) // TH32CS_SNAPTHREAD
	if snapshot == ^uintptr(0) {
		return errors.New("无法定位本次挂起的Go检查线程")
	}
	defer syscall.CloseHandle(syscall.Handle(snapshot))
	entry := threadEntry{Size: uint32(unsafe.Sizeof(threadEntry{}))}
	ok, _, _ = threadFirst.Call(snapshot, uintptr(unsafe.Pointer(&entry)))
	resumed := false
	for ok != 0 {
		if entry.Owner == uint32(cmd.Process.Pid) {
			thread, _, _ := openThread.Call(0x2, 0, uintptr(entry.ID)) // THREAD_SUSPEND_RESUME
			if thread == 0 {
				return errors.New("无法打开本次Go检查线程")
			}
			count, _, _ := resumeThread.Call(thread)
			syscall.CloseHandle(syscall.Handle(thread))
			if uint32(count) == 0xffffffff {
				return errors.New("无法恢复本次Go检查线程")
			}
			resumed = true
		}
		entry.Size = uint32(unsafe.Sizeof(entry))
		ok, _, _ = threadNext.Call(snapshot, uintptr(unsafe.Pointer(&entry)))
	}
	if !resumed {
		return errors.New("未找到本次Go检查线程")
	}
	return nil
}
func (s *processScope) kill(_ *exec.Cmd) error {
	ok, _, _ := terminateJob.Call(uintptr(s.job), 1)
	if ok == 0 {
		return errors.New("本次Windows依赖检查进程树回收失败")
	}
	return nil
}
func (s *processScope) close() {
	if s.job != 0 {
		syscall.CloseHandle(s.job)
		s.job = 0
	}
}
JOBS_SOURCE_5
  cat > "$1/qr-src/LICENSE-go-qrcode.txt" <<'JOBS_SOURCE_6' || return 1
Copyright (c) 2014 Tom Harwood

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
THE SOFTWARE.
JOBS_SOURCE_6
  cat > "$1/qr-src/go.mod" <<'JOBS_SOURCE_7' || return 1
module jobs.local/deployqr

go 1.24.0

require github.com/skip2/go-qrcode v0.0.0-20200617195104-da1b6568686e
JOBS_SOURCE_7
  cat > "$1/qr-src/go.sum" <<'JOBS_SOURCE_8' || return 1
github.com/skip2/go-qrcode v0.0.0-20200617195104-da1b6568686e h1:MRM5ITcdelLK2j1vwZ3Je0FKVCfqOLp5zO6trqMLYs0=
github.com/skip2/go-qrcode v0.0.0-20200617195104-da1b6568686e/go.mod h1:XV66xRDqSt+GTGFMVlhk3ULuV0y9ZmzeVGR4mloJI3M=
JOBS_SOURCE_8
  cat > "$1/qr-src/main.go" <<'JOBS_SOURCE_9' || return 1
// Deployment URL cards are generated locally; addresses never leave this process.
package main

import (
	"bytes"
	"flag"
	"fmt"
	"html/template"
	"image"
	"image/color"
	"image/png"
	"io"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"time"

	qrcode "github.com/skip2/go-qrcode"
)

type entries []string

func (e *entries) String() string     { return strings.Join(*e, ",") }
func (e *entries) Set(s string) error { *e = append(*e, s); return nil }

type card struct {
	Label, URL, SVG string
	Image           template.HTML
	Bitmap          [][]bool
}
type page struct {
	Title, Generated string
	Cards            []card
	Expired          bool
}

const pageHTML = `<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src 'self' data:;"><title>{{.Title}}</title><style>body{font:16px system-ui,sans-serif;background:#eef2f7;color:#172236;margin:0;padding:24px}main{max-width:940px;margin:auto}h1{font-size:26px}.cards{display:flex;flex-wrap:wrap;gap:24px}.card{background:white;border:1px solid #d5dce5;border-radius:16px;padding:24px;flex:1 1 300px;min-width:0}.qr{background:#fff;max-width:360px;margin:auto}.qr svg{width:100%;height:auto;display:block}a{color:#0759bd;overflow-wrap:anywhere}textarea{width:100%;box-sizing:border-box;min-height:72px;padding:12px;font:14px monospace;margin:16px 0}small{color:#48566b}.notice{border-left:4px solid #c56c00;padding:12px;background:#fff5de}</style><main><h1>{{.Title}}</h1>{{if .Expired}}<p class="notice">本次部署已结束，此页二维码已失效。请重新部署并使用新页面。</p>{{else}}<p class="notice">扫码打开对应入口，再按页面要求登录。二维码只包含下面的访问地址。临时地址仅在本次服务与隧道运行期间有效；重新部署后请使用新码。</p><div class="cards">{{range .Cards}}<section class="card"><h2>{{.Label}}</h2><div class="qr">{{.Image}}</div><textarea readonly aria-label="{{.Label}}完整地址">{{.URL}}</textarea><a href="{{.URL}}" rel="noreferrer">打开{{.Label}}</a> · <a href="{{.SVG}}" download>保存二维码 SVG</a></section>{{end}}</div>{{end}}<p><small>生成时间：{{.Generated}}。地址与二维码生成成功不代表公网验收通过；请用手机实际验证登录、写入与刷新重读。</small></p></main></html>`

// Reject credential-bearing or wildcard addresses before displaying or encoding anything.
func parseCard(raw string) (card, error) {
	label, address, ok := strings.Cut(raw, "|")
	if !ok || strings.TrimSpace(label) == "" || strings.ContainsAny(raw, "\r\n\t\x1b") {
		return card{}, fmt.Errorf("入口必须为 标题|完整HTTP地址，不能含控制字符")
	}
	u, err := url.Parse(address)
	if err != nil || (u.Scheme != "http" && u.Scheme != "https") || u.Hostname() == "" || u.Opaque != "" {
		return card{}, fmt.Errorf("入口必须为完整HTTP或HTTPS地址")
	}
	if u.User != nil {
		return card{}, fmt.Errorf("入口不能含账户凭据")
	}
	query, err := url.ParseQuery(u.RawQuery)
	if err != nil {
		return card{}, fmt.Errorf("入口查询参数无效")
	}
	fragment, _ := url.ParseQuery(u.Fragment)
	for _, fields := range []url.Values{query, fragment} {
		for key := range fields {
			switch strings.ToLower(key) {
			case "token", "access_token", "refresh_token", "password", "passwd", "secret", "api_key", "apikey", "authorization", "credential", "session", "sessionid", "code", "signature", "sig":
				return card{}, fmt.Errorf("入口不能含认证或签名参数")
			}
		}
	}
	if u.Hostname() == "0.0.0.0" || u.Hostname() == "::" {
		return card{}, fmt.Errorf("监听通配地址不能作为访问入口")
	}
	qr, err := qrcode.New(address, qrcode.Medium)
	if err != nil {
		return card{}, fmt.Errorf("二维码内容过长或无法编码")
	}
	return card{Label: label, URL: address, Bitmap: qr.Bitmap()}, nil
}

// Keep the encoder's four-module quiet zone and use integer-aligned black cells.
func svgFor(c card) string {
	n := len(c.Bitmap)
	var b strings.Builder
	fmt.Fprintf(&b, `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d" shape-rendering="crispEdges" role="img" aria-label="访问二维码"><rect width="100%%" height="100%%" fill="white"/><path fill="black" d="`, n, n, n*8, n*8)
	for y, row := range c.Bitmap {
		for x, dark := range row {
			if dark {
				fmt.Fprintf(&b, "M%d %dh1v1h-1z", x, y)
			}
		}
	}
	b.WriteString(`"/></svg>`)
	return b.String()
}

// Only owned ordinary output files may be atomically replaced.
func writeOutput(dir, name string, data []byte) error {
	destination := filepath.Join(dir, name)
	if st, err := os.Lstat(destination); err == nil && !st.Mode().IsRegular() {
		return fmt.Errorf("拒绝替换非普通输出文件")
	} else if err != nil && !os.IsNotExist(err) {
		return err
	}
	tmp, err := os.CreateTemp(dir, ".qr-*")
	if err != nil {
		return err
	}
	defer os.Remove(tmp.Name())
	if _, err = tmp.Write(data); err != nil {
		tmp.Close()
		return err
	}
	if err = tmp.Close(); err != nil {
		return err
	}
	return os.Rename(tmp.Name(), destination)
}

// ANSI fixes the foreground/background; narrow and plain terminals use the local page.
func terminalCard(out io.Writer, c card, width int, ansi bool) {
	fmt.Fprintf(out, "\n%s\n%s\n", c.Label, c.URL)
	_, noColor := os.LookupEnv("NO_COLOR")
	if !ansi || noColor || width < len(c.Bitmap)+2 {
		fmt.Fprintln(out, "终端未显示方块码，请打开下方本地二维码页面。")
		return
	}
	for y := 0; y < len(c.Bitmap); y += 2 {
		fmt.Fprint(out, "\x1b[30;47m")
		for x := range c.Bitmap[y] {
			top := c.Bitmap[y][x]
			bottom := y+1 < len(c.Bitmap) && c.Bitmap[y+1][x]
			switch {
			case top && bottom:
				fmt.Fprint(out, "█")
			case top:
				fmt.Fprint(out, "▀")
			case bottom:
				fmt.Fprint(out, "▄")
			default:
				fmt.Fprint(out, " ")
			}
		}
		fmt.Fprintln(out, "\x1b[0m")
	}
}

func run(args []string, out io.Writer) error {
	fs := flag.NewFlagSet("deployqr", flag.ContinueOnError)
	fs.SetOutput(io.Discard)
	var values entries
	dir := fs.String("output-dir", "", "本次运行独占的输出目录")
	title := fs.String("title", "部署访问入口", "页面标题")
	width := fs.Int("terminal-width", 0, "终端列数；0仅生成文件")
	ansi := fs.Bool("ansi", false, "终端允许黑白ANSI二维码")
	expire := fs.Bool("expire", false, "将本次页面标记失效")
	fs.Var(&values, "entry", "入口标题|完整URL，可重复")
	if err := fs.Parse(args); err != nil {
		return fmt.Errorf("二维码参数无效")
	}
	if *dir == "" || fs.NArg() != 0 || (!*expire && len(values) == 0) {
		return fmt.Errorf("需要 --output-dir 和至少一个 --entry")
	}
	var cards []card
	for _, raw := range values {
		c, err := parseCard(raw)
		if err != nil {
			return err
		}
		cards = append(cards, c)
	}
	// Validate before writing; do not follow a symlink output directory.
	if st, err := os.Lstat(*dir); err == nil && (!st.IsDir() || st.Mode()&os.ModeSymlink != 0) {
		return fmt.Errorf("二维码目录不能为符号链接或文件")
	} else if err != nil && !os.IsNotExist(err) {
		return err
	}
	if err := os.MkdirAll(*dir, 0700); err != nil {
		return err
	}
	for i := range cards {
		cards[i].SVG = fmt.Sprintf("%02d.svg", i+1)
		cards[i].Image = template.HTML(svgFor(cards[i]))
		if err := writeOutput(*dir, cards[i].SVG, []byte(cards[i].Image)); err != nil {
			return err
		}
		n := len(cards[i].Bitmap) * 8
		img := image.NewGray(image.Rect(0, 0, n, n))
		for y := 0; y < n; y++ {
			for x := 0; x < n; x++ {
				shade := color.Gray{Y: 255}
				if cards[i].Bitmap[y/8][x/8] {
					shade.Y = 0
				}
				img.SetGray(x, y, shade)
			}
		}
		var raster bytes.Buffer
		if err := png.Encode(&raster, img); err != nil {
			return err
		}
		if err := writeOutput(*dir, fmt.Sprintf("%02d.png", i+1), raster.Bytes()); err != nil {
			return err
		}
	}
	t, err := template.New("page").Parse(pageHTML)
	if err != nil {
		return err
	}
	var b bytes.Buffer
	if err := t.Execute(&b, page{Title: *title, Generated: time.Now().Format(time.RFC3339), Cards: cards, Expired: *expire}); err != nil {
		return err
	}
	if err := writeOutput(*dir, "index.html", b.Bytes()); err != nil {
		return err
	}
	if !*expire {
		for _, c := range cards {
			terminalCard(out, c, *width, *ansi)
		}
		abs, _ := filepath.Abs(filepath.Join(*dir, "index.html"))
		fmt.Fprintf(out, "\n本地二维码页面（浏览器打开）：\n%s\n", abs)
	}
	return nil
}
func main() {
	if err := run(os.Args[1:], os.Stdout); err != nil {
		fmt.Fprintln(os.Stderr, "二维码未生成：", err)
		os.Exit(1)
	}
}
JOBS_SOURCE_9
)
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
  show_script_intro_and_wait "$@" # 先展示影响并确认，检查和计划保持只读。
  handle_readonly_modes # 完成只读审阅后立即退出。
  initialize_deploy_selection # 在临时目录引导菜单与日志。
  prepare_fzf # 复用健康选择器，缺失才准备机器环境副本。
  local page=mode decision previous
  initialize_database_reset_tool
  local original_root="$RUNTIME_ROOT" reset_arg
  # 回退前恢复仅供本轮使用的运行位置和存储候选。
  local original_data="${WB_DATA_DIR-}" original_key="${WB_KEY_FILE-}"
  local original_dsn="${WB_TIDB_DSN-}" original_tls="${WB_REQUIRE_DB_TLS-}" original_backup="${WB_BACKUP_DIR-}"
  local original_pg_file="${WB_POSTGRES_DSN_FILE-}" original_pg_file_set="${WB_POSTGRES_DSN_FILE+x}"
  local original_data_set="${WB_DATA_DIR+x}" original_key_set="${WB_KEY_FILE+x}"
  local original_dsn_set="${WB_TIDB_DSN+x}" original_tls_set="${WB_REQUIRE_DB_TLS+x}" original_backup_set="${WB_BACKUP_DIR+x}"
  while :; do
    decision=0
    case "$page" in
      mode|scope|tunnel)
        select_deploy_mode "$page" || exit "$?"
        previous=scope
        [ "$DEPLOY_MODE" != server ] || previous=mode
        RUNTIME_ROOT="$original_root"
        ISOLATED_DEBUG_RUNTIME=0
        MIGRATED_POSTGRES_PROFILE=0
        if [ -n "$original_data_set" ]; then export WB_DATA_DIR="$original_data"; else unset WB_DATA_DIR; fi
        if [ -n "$original_key_set" ]; then export WB_KEY_FILE="$original_key"; else unset WB_KEY_FILE; fi
        if [ -n "$original_dsn_set" ]; then export WB_TIDB_DSN="$original_dsn"; else unset WB_TIDB_DSN; fi
        if [ -n "$original_tls_set" ]; then export WB_REQUIRE_DB_TLS="$original_tls"; else unset WB_REQUIRE_DB_TLS; fi
        if [ -n "$original_backup_set" ]; then export WB_BACKUP_DIR="$original_backup"; else unset WB_BACKUP_DIR; fi
        if [ -n "$original_pg_file_set" ]; then export WB_POSTGRES_DSN_FILE="$original_pg_file"; else unset WB_POSTGRES_DSN_FILE; fi
        configure_lan_runtime
        case "$DEPLOY_MODE" in
          lan) page=lan ;;
          local) page=public ;;
          *) page=reset ;;
        esac
        ;;
      lan)
        configure_lan_access || decision=$?
        case "$decision" in
          10) page=scope ;;
          0) previous=lan; page=reset ;;
          130) exit 0 ;;
          *) exit "$decision" ;;
        esac
        ;;
      public)
        configure_tunnel_access || decision=$?
        case "$decision" in
          10) page=scope ;;
          0) previous=public; page=reset ;;
          130) exit 0 ;;
          *) exit "$decision" ;;
        esac
        ;;
      reset)
        local -a reset_args=()
        [ "$ISOLATED_DEBUG_RUNTIME" != 1 ] || reset_args=(--lan)
        configure_postgres_storage
        offer_database_reset_before_deploy "$PROJECT_DIR/部署/MacOS/数据库数据归零.command" "${reset_args[@]}" || decision=$?
        case "$decision" in
          10) page="$previous" ;;
          0) break ;;
          *) exit "$decision" ;;
        esac
        ;;
    esac
  done
  DEPLOY_STARTED="$SECONDS"
  log_message '1;31' '关闭此运行终端，服务将结束'
  initialize_runtime # 访问范围确认后，才写入该模式的运行目录。
  deploy_state_begin_selected # 模式及公开范围确认后串行接管同项目旧实例。
  run_deploy_stage '准备 Go 工具' prepare_go || exit "$?"
  configure_paths # 设置本项目机器缓存与回环路径，不修改全局工具。
  run_deploy_stage '构建依赖版本检查工具' prepare_dependency_resolver || exit "$?"
  prepare_latest_tools || exit "$?"
  run_deploy_stage '核对业务依赖' check_business_dependencies || exit "$?"
  offer_backend_dependency_update || exit "$?"
  run_deploy_stage '编译维修工作台' build_workbench || exit "$?"
  if [ "$DEPLOY_MODE" = local ] || [ "$DEPLOY_MODE" = lan ]; then
    run_deploy_stage '构建离线二维码工具' prepare_access_qr || true
  fi
  prepare_local_tls # 本地模式签发本轮 HTTPS 证书。
  run_deploy_stage '启动后端与健康检查' start_and_check_backend || exit "$?"
  deploy_state_release_handoff # 新后端健康后释放重启交接门禁。
  [ "$DEPLOY_MODE" = local ] || show_deployment_result
  start_tunnel # 仅已确认本地公开演示时建立隧道。
  [ "$DEPLOY_MODE" = local ] || finish_deploy_timing
  [ -n "$TUNNEL_PID" ] || open_deployment_website
  monitor_processes # 监控本次子进程并在结束时清理。
}

main "$@"
