#!/usr/bin/env bash
# ============================================================================
#  MineFlareX Installer - Advanced VPS & Hosting Management
#  Run:  bash <(curl -s https://install.axzahost.fun/install.sh)
# ============================================================================
set -uo pipefail

MFX_VERSION="1.2.0"
BASE_URL="${MFX_BASE_URL:-https://install.axzahost.fun}"
BOT_REPO="${MFX_BOT_REPO:-https://github.com/mineflarex-collab/Bvm-v1bot.git}"
PANEL_ZIP_URL="${MFX_PANEL_ZIP:-$BASE_URL/minepanel.zip}"   # panel is installed from this single zip (no GitHub folders needed)
PANEL_REPO="${MFX_PANEL_REPO:-https://github.com/mineflarex-collab/mineflarex-panel.git}"   # <- your minePanel repo (project root = install.sh + server.js)
PANEL_HOME="${MFX_PANEL_HOME:-/opt/minepanel}"
INSTALL_ROOT="/opt/mineflarex"
PANEL_DIR="$INSTALL_ROOT/mineflarex-panel"
BOT_DIR="$INSTALL_ROOT/Bvm-v1bot"
BVMP_ZIP_URL="${MFX_BVMP_ZIP:-$BASE_URL/bvmpanel.zip}"   # BVM panel zip, hosted next to minepanel.zip (zip root must contain install.sh)
BVMP_DIR="$INSTALL_ROOT/Bvm-panel"
STATE_DIR="/var/lib/mineflarex"
LOG_DIR="/var/log/mineflarex"

LOG_FILE=/dev/null
TMP=""
PM=""
VIRT=""
VIRT_LABEL=""
KEY=""
MSG=""
REDRAW=""
RESIZED=0
STAGE_TOTAL=0
STAGE_DONE=0
SPIN_OUT=""
SPIN_RC=0
FS=0
THEME_MODE=16
PREF_COLOR=""
PREF_UNI=""
BOOT_SOFT=0
BOOT_TOTAL=5
BOOT_DONE=0
SPL_BAR=0; SPL_STAT=0; SPL_CHK=0; SPL_N=0; SPL_PCT=0
CUR_USR_L=""; CUR_USR_D=""; CUR_KEY=""; CUR_TITLE=""; CUR_FN=""; CUR_UPD=""; CUR_REI=""; CUR_USR=""; CUR_INFO=()
PANEL_WIPE=0
BOX_DELAY=0
BDG=""
IN_OP=0; ABORT=0; SPIN_PID=""; ROLLBACK_FN=""; ABORT_MSG=""
CUR_UNI=""; CUR_CTL=""; UNI_BACKUPS=0
RB_DIR=""; RB_BACKUP=""; RB_HOME_PRE=0; RB_USER_PRE=0; RB_TMAIL=""

# ----------------------------------------------------------------------------
#  Core helpers: logging, locale, theme, screen
# ----------------------------------------------------------------------------
log() { printf '[%s] %s\n' "$(date '+%F %T')" "$*" >>"$LOG_FILE" 2>/dev/null || true; }

cleanup() {
  [ -n "${SPIN_PID:-}" ] && kill_tree "$SPIN_PID" KILL
  leave_fullscreen 2>/dev/null
  printf '\e[?25h\e[0m' 2>/dev/null
  [ -n "${TMP:-}" ] && rm -rf "$TMP"
}

apt_update() {   # a broken third-party repo must not stop an install: retry once, then continue with cached indexes
  apt-get update -y >>"$LOG_FILE" 2>&1 && return 0
  log "apt-get update reported errors - retrying once"
  sleep 3
  apt-get update -y >>"$LOG_FILE" 2>&1 || log "apt-get update still reports errors (some repository failed) - continuing with cached indexes"
  return 0
}

setup_locale() {
  UTF=0
  case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in
    *UTF-8*|*utf-8*|*UTF8*|*utf8*) UTF=1 ;;
  esac
  if (( ! UTF )) && locale -a 2>/dev/null | grep -qi '^c\.utf'; then
    export LC_ALL=C.UTF-8; UTF=1
  fi
  if (( UTF )); then
    local _t='◆'
    if (( ${#_t} != 1 )); then
      locale -a 2>/dev/null | grep -qi '^c\.utf' && export LC_ALL=C.UTF-8
      _t='◆'; (( ${#_t} == 1 )) || UTF=0
    fi
  fi
  case "${MFX_UNICODE:-$PREF_UNI}" in 0) UTF=0 ;; esac
  if (( UTF )); then
    TL='╭'; TR='╮'; BL='╰'; BR='╯'; H='─'; V='│'; ML='├'; MR='┤'; DOT='●'; DOT0='○'
    BLK='█'; BARF='█'; BARE='░'; OK='✔'; BAD='✘'; ARW='▶'; WRN='!'
    SPIN=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
  else
    TL='+'; TR='+'; BL='+'; BR='+'; H='-'; V='|'; ML='+'; MR='+'; DOT='*'; DOT0='-'
    BLK='#'; BARF='#'; BARE='-'; OK='OK'; BAD='XX'; ARW='>'; WRN='!'
    SPIN=('|' '/' '-' '\')
  fi
}

setup_theme() {
  # Fully automatic - nothing to choose. Best mode is detected from the terminal.
  # (Advanced) force a mode:  MFX_COLOR=true | 256 | 16 | mono
  local mode="${MFX_COLOR:-auto}"
  if [ "$mode" = auto ]; then
    if [ -n "${NO_COLOR:-}" ] || [ "${TERM:-dumb}" = dumb ]; then mode=mono
    elif [[ ${COLORTERM:-} == *truecolor* || ${COLORTERM:-} == *24bit* ]]; then mode=true
    elif [[ ${TERM:-} == *256color* || ${TERM:-} == xterm* || ${TERM:-} == screen* || ${TERM:-} == tmux* ]]; then mode=256
    else mode=16; fi
  fi
  case "$mode" in
    true)   # purple background, white + lavender text (purple -> white mix)
      P=$'\e[38;2;214;188;255m'
      SH=($'\e[38;2;176;128;255m' $'\e[38;2;196;156;255m' $'\e[38;2;216;188;255m' $'\e[38;2;236;222;255m' $'\e[38;2;255;255;255m')
      BGC=$'\e[48;2;58;26;122m'
      DIM=$'\e[38;2;203;186;244m'
      WHT=$'\e[38;2;255;255;255m'; GRN=$'\e[38;2;140;255;196m'; RED=$'\e[38;2;255;140;170m'; YEL=$'\e[38;2;255;228;130m'
      BDG=$'\e[48;2;246;241;255m\e[38;2;88;40;190m' ;;
    256)
      P=$'\e[38;5;183m'
      SH=($'\e[38;5;141m' $'\e[38;5;147m' $'\e[38;5;183m' $'\e[38;5;189m' $'\e[38;5;255m')
      BGC=$'\e[48;5;54m'
      DIM=$'\e[38;5;189m'
      WHT=$'\e[38;5;255m'; GRN=$'\e[38;5;121m'; RED=$'\e[38;5;211m'; YEL=$'\e[38;5;229m'
      BDG=$'\e[48;5;255m\e[38;5;54m' ;;
    mono)
      P=""; SH=("" "" "" "" ""); BGC=""; DIM=""; WHT=""; GRN=""; RED=""; YEL=""; BDG=$'\e[7m' ;;
    *)      # old 8-color terminals: plain 30-37 codes only
      mode=16
      P=$'\e[37m'
      SH=($'\e[37m' $'\e[37m' $'\e[37m' $'\e[37m' $'\e[37m')
      BGC=$'\e[45m'
      DIM=$'\e[37m'
      WHT=$'\e[37m'; GRN=$'\e[32m'; RED=$'\e[31m'; YEL=$'\e[33m'
      BDG=$'\e[47m\e[35m' ;;
  esac
  THEME_MODE=$mode
  case "$mode" in 16) BLD="" ;; mono) BLD=$'\e[1m'; [ "${TERM:-dumb}" = dumb ] && BLD="" ;; *) BLD=$'\e[1m' ;; esac
  RST=$'\e[0m'"$BGC"
}

update_dims() {
  local sz r c
  sz=$(stty size </dev/tty 2>/dev/null) || sz=""
  r=${sz% *}; c=${sz#* }
  [[ $r =~ ^[0-9]+$ ]] && (( r > 0 )) || r=$(tput lines 2>/dev/null)
  [[ $c =~ ^[0-9]+$ ]] && (( c > 0 )) || c=$(tput cols 2>/dev/null)
  [[ $r =~ ^[0-9]+$ ]] && (( r > 0 )) || r=${LINES:-24}
  [[ $c =~ ^[0-9]+$ ]] && (( c > 0 )) || c=${COLUMNS:-80}
  [[ $r =~ ^[0-9]+$ ]] || r=24
  [[ $c =~ ^[0-9]+$ ]] || c=80
  ROWS=$r; COLS=$c
  W=$((COLS - 2)); (( W > 76 )) && W=76; (( W < 28 )) && W=28
  PAD=$(( (COLS - W) / 2 )); (( PAD < 0 )) && PAD=0
}

clear_screen() {   # [top_padding_lines]
  local v=${1:-0}
  printf '%s\e[H\e[2J\e[3J' "$RST"
  (( v > 0 )) && printf '%*s' "$v" '' | tr ' ' '\n'
  return 0
}

enter_fullscreen() {
  if [ -t 1 ] && [ "${TERM:-dumb}" != dumb ] && [ "${MFX_FULLSCREEN:-1}" != 0 ]; then
    FS=1; printf '\e[?1049h%s\e[H\e[2J' "$RST"
  else
    FS=0
  fi
}
leave_fullscreen() { (( FS )) && printf '\e[0m\e[?25h\e[?1049l'; FS=0; return 0; }

box_tick() { [ "${BOX_DELAY:-0}" = 0 ] || sleep "$BOX_DELAY" 2>/dev/null || true; return 0; }
rep() { local n=$2 s; (( n <= 0 )) && return 0; printf -v s '%*s' "$n" ''; printf '%s' "${s// /$1}"; }

# ----------------------------------------------------------------------------
#  Box drawing
# ----------------------------------------------------------------------------
grad_line() {   # left_char fill_char right_char : pink -> cyan gradient border line
  local n=$(( W - 2 )) i out="" 
  out+="${SH[0]}$1"
  for (( i = 0; i < n; i++ )); do out+="${SH[$(( i * 5 / n ))]}$2"; done
  out+="${SH[4]}$3"
  printf '%*s%s%s\n' "$PAD" '' "$out" "$RST"; box_tick
}
box_top() { grad_line "$TL" "$H" "$TR"; }
box_bot() { grad_line "$BL" "$H" "$BR"; }
box_sep() { grad_line "$ML" "$H" "$MR"; }

box_raw_l() {  # colored_text visible_len
  local txt=$1 sp=$(( W - 4 - $2 ))
  (( sp < 0 )) && sp=0
  printf '%*s%s%s%s %s%*s %s%s%s\n' "$PAD" '' "$P" "$V" "$RST" "$txt" "$sp" '' "$P" "$V" "$RST"; box_tick
}
box_raw_c() {
  local txt=$1 vlen=$2 inner=$(( W - 2 )) lead trail
  lead=$(( (inner - vlen) / 2 )); (( lead < 0 )) && lead=0
  trail=$(( inner - vlen - lead )); (( trail < 0 )) && trail=0
  printf '%*s%s%s%s%*s%s%*s%s%s%s\n' "$PAD" '' "$P" "$V" "$RST" "$lead" '' "$txt" "$trail" '' "$P" "$V" "$RST"; box_tick
}
box_blank() { box_raw_l "" 0; }
box_row()    { local t=${1:0:$((W-4))} c=${2:-$WHT}; box_raw_l "$c$t$RST" "${#t}"; }
box_center() { local t=${1:0:$((W-4))} c=${2:-$WHT}; box_raw_c "$c$t$RST" "${#t}"; }
box_kv() {     # key label desc   (key shown as [n], digit in bright white)
  local key=$1 lab desc=$3 room k=${1//[\[\]]/}
  printf -v lab '%-18s' "$2"
  room=$(( W - 4 - ${#k} - 2 - 2 - ${#lab} - 1 ))
  desc=${desc:0:$(( room > 0 ? room : 0 ))}
  box_raw_l "${P}${BLD}[${WHT}${k}${P}]${RST}  ${WHT}${BLD}${lab}${RST} ${DIM}${desc}${RST}" $(( ${#k} + 2 + 2 + ${#lab} + 1 + ${#desc} ))
}
box_info() {   # label value   (aligned info row)
  local lab v
  printf -v lab '%-8s' "$1"
  v=${2:0:$(( W - 4 - 8 - 3 ))}
  box_raw_l "${P}${BLD}${lab}${RST} ${DIM}${V}${RST} ${WHT}${v}${RST}" $(( 8 + 3 + ${#v} ))
}
grad_text() {  # text -> gradient string (purple -> white)
  local t=$1 n=${#1} i c out="$BLD"
  for (( i = 0; i < n; i++ )); do
    c=${t:i:1}
    if [ "$c" = " " ]; then out+=" "; else out+="${SH[$(( i * 5 / n ))]}${c}"; fi
  done
  printf '%s%s' "$out" "$RST"
}
box_grad() { local t=${1:0:$((W-4))}; box_raw_c "$(grad_text "$t")" "${#t}"; }
draw_anim() { BOX_DELAY=0.018; "$1"; BOX_DELAY=0; }

# ----------------------------------------------------------------------------
#  Logo / headers
# ----------------------------------------------------------------------------
glyph() {   # classic blocky font (ASCII fallback)
  case $1 in
    M) G=("#   #" "## ##" "# # #" "#   #" "#   #") ;;
    I) G=("#####" "  #  " "  #  " "  #  " "#####") ;;
    N) G=("#   #" "##  #" "# # #" "#  ##" "#   #") ;;
    E) G=("#####" "#    " "#### " "#    " "#####") ;;
    F) G=("#####" "#    " "#### " "#    " "#    ") ;;
    L) G=("#    " "#    " "#    " "#    " "#####") ;;
    A) G=(" ### " "#   #" "#####" "#   #" "#   #") ;;
    R) G=("#### " "#   #" "#### " "#  # " "#   #") ;;
    X) G=("#   #" " # # " "  #  " " # # " "#   #") ;;
  esac
}

sglyph() {  # bold half-block font, 3 rows
  case $1 in
    M) G=("█▀▄▀█" "█ ▀ █" "▀   ▀") ;;
    I) G=("▀█▀" " █ " "▄█▄") ;;
    N) G=("█▄ █" "█ ▀█" "▀  ▀") ;;
    E) G=("█▀▀" "█▀▀" "▀▀▀") ;;
    F) G=("█▀▀" "█▀▀" "▀  ") ;;
    L) G=("█  " "█  " "▀▀▀") ;;
    A) G=("▄▀▄" "█▀█" "▀ ▀") ;;
    R) G=("█▀▄" "█▀▄" "▀ ▀") ;;
    X) G=("▀▄▀" " █ " "▄▀▄") ;;
  esac
}

build_logo() {
  LOGO=(); LOGO_H=5; LOGO_W=59
  local r ch line i n c idx out
  if (( UTF )); then
    LOGO_H=3
    for r in 0 1 2; do
      line=""
      for ch in M I N E F L A R E X; do sglyph "$ch"; line+="${G[r]} "; done
      LOGO+=("${line% }")
    done
    LOGO_W=${#LOGO[0]}
    LOGO_RAW=("${LOGO[@]}")
    for r in 0 1 2; do          # left-to-right purple gradient
      line=${LOGO[r]}; n=${#line}; out="$BLD"
      for (( i = 0; i < n; i++ )); do
        c=${line:i:1}
        if [ "$c" = " " ]; then out+=" "; else out+="${SH[$(( i * 5 / n ))]}${c}"; fi
      done
      LOGO[r]="$out"
    done
  else
    for r in 0 1 2 3 4; do
      line=""
      for ch in M I N E F L A R E X; do glyph "$ch"; line+="${G[r]} "; done
      line=${line% }
      LOGO+=("${SH[r]}${BLD}${line//\#/$BLK}")
    done
  fi
}

header_full() {
  clear_screen "$(( (ROWS - (LOGO_H + 18)) / 2 ))"
  box_top
  box_blank
  if (( W >= LOGO_W + 4 )); then
    local r
    for (( r = 0; r < LOGO_H; r++ )); do box_raw_c "${LOGO[r]}${RST}" "$LOGO_W"; done
  else
    box_center "M I N E F L A R E X" "$P$BLD"
  fi
  box_blank
  box_center "ADVANCED VPS & HOSTING MANAGEMENT" "$WHT$BLD"
  box_center "v$MFX_VERSION  ·  install.axzahost.fun" "$DIM"
  (( UTF )) && box_center "◆  One command  ·  Full setup  ·  Zero stress  ◆" "$P"
  box_sep
}

header_small() {
  clear_screen
  box_top
  box_grad "M I N E F L A R E X"
  box_center "ADVANCED VPS & HOSTING MANAGEMENT" "$DIM"
  box_sep
  box_center "$( (( UTF )) && printf '◆  %s  ◆' "$1" || printf '%s' "$1")" "$WHT$BLD"
  box_sep
}

# ----------------------------------------------------------------------------
#  Input helpers
# ----------------------------------------------------------------------------
read_key() {
  local k rc
  while true; do
    if (( ABORT )); then KEY=n; return 0; fi     # Ctrl+C during an operation: any question is answered "no"
    IFS= read -rsn1 -t 0.3 k </dev/tty; rc=$?
    if (( rc == 0 )); then KEY=$k; return 0
    elif (( rc > 128 )); then
      if (( RESIZED )); then
        RESIZED=0; update_dims
        [ -n "${REDRAW:-}" ] && "$REDRAW"
      fi
    else
      KEY=""; return 1
    fi
  done
}
drain_esc() { IFS= read -rsn2 -t 0.05 _ </dev/tty || true; }
press_any_key() { printf '\n%*s%sPress any key to continue...%s' "$PAD" '' "$DIM" "$RST"; read_key || exit 0; }
ask_yn() {
  printf '\n  %s?%s %s %s[y/N]%s ' "$YEL" "$RST" "$1" "$DIM" "$RST"
  read_key || exit 0
  printf '%s\n' "${KEY:-n}"
  [[ $KEY == [yY] ]]
}

# ----------------------------------------------------------------------------
#  Spinner / progress engine (progress % = completed real stages)
# ----------------------------------------------------------------------------
bar() {   # pct [width]  - purple gradient fill
  local pct=$1 w=${2:-20} f i out=""
  f=$(( pct * w / 100 ))
  for (( i = 0; i < f; i++ )); do out+="${SH[$(( i * 5 / f ))]}${BARF}"; done
  printf '%s%s%s%s' "$out" "$DIM" "$(rep "$BARE" $(( w - f )))" "$RST"
}

spin_run() {   # label cmd...   (cmd runs in background; stdout captured in SPIN_OUT)
  local label=$1; shift
  local outf pid i=0 pct t0=$SECONDS el ticks=0
  outf=$(mktemp "$TMP/out.XXXXXX")
  printf '\e[?25l'
  "$@" >"$outf" 2>>"$LOG_FILE" &
  pid=$!; SPIN_PID=$pid
  while kill -0 "$pid" 2>/dev/null; do
    if (( ABORT )); then      # Ctrl+C: stop the background job (TERM first, KILL after ~3 s)
      ticks=$((ticks + 1))
      (( ticks == 1 )) && kill_tree "$pid" TERM
      (( ticks == 30 )) && kill_tree "$pid" KILL
    fi
    if (( STAGE_TOTAL > 0 )); then
      # live percent: starts at the finished-stages value and creeps toward the next stage's value while this stage runs
      local lo=$(( STAGE_DONE * 100 / STAGE_TOTAL )) hi=$(( (STAGE_DONE + 1) * 100 / STAGE_TOTAL ))
      pct=$(( lo + (hi - lo) * (900 * i / (i + 100)) / 1000 ))
      printf '\r\e[K  %s%s%s %s  [%s] %s%3d%%%s' "$P" "${SPIN[i % ${#SPIN[@]}]}" "$RST" "$label" "$(bar "$pct")" "$WHT" "$pct" "$RST"
    else
      printf '\r\e[K  %s%s%s %s' "$P" "${SPIN[i % ${#SPIN[@]}]}" "$RST" "$label"
    fi
    el=$(( SECONDS - t0 )); (( el > 0 )) && printf ' %s%ss%s' "$DIM" "$el" "$RST"
    i=$((i + 1)); sleep 0.1
  done
  wait "$pid"; SPIN_RC=$?
  SPIN_PID=""
  SPIN_OUT=$(<"$outf"); rm -f "$outf"
  printf '\r\e[K\e[?25h'
  return "$SPIN_RC"
}

check() {      # label cmd...  -> prints result line
  local label=$1; shift
  spin_run "$label" "$@"; local rc=$?
  local first=${SPIN_OUT%%$'\n'*}
  if (( rc == 0 )); then
    printf '  %s%s%s %s' "$GRN" "$OK" "$RST" "$label"
    [ -n "$first" ] && printf '  %s%s%s' "$DIM" "$first" "$RST"
    printf '\n'
  else
    printf '  %s%s%s %s\n' "$RED" "$BAD" "$RST" "$label"
  fi
  log "check '$label' rc=$rc ${first}"
  return "$rc"
}

show_error() {  # label rc
  printf '  %s%s%s %s%s failed%s (exit %s)\n' "$RED" "$BAD" "$RST" "$BLD" "$1" "$RST" "$2"
  printf '\n  %s%sERROR DETAILS%s\n' "$RED" "$BLD" "$RST"
  if [ -n "$SPIN_OUT" ]; then
    printf '%s\n' "$SPIN_OUT" | tail -n 5 | cut -c1-$((COLS - 6)) | sed "s/^/    ${RED}/;s/\$/${RST}/"
  fi
  if [ "$LOG_FILE" != /dev/null ] && [ -s "$LOG_FILE" ]; then
    printf '  %sLast log lines (%s):%s\n' "$DIM" "$LOG_FILE" "$RST"
    tail -n 6 "$LOG_FILE" | cut -c1-$((COLS - 6)) | sed "s/^/    ${DIM}/;s/\$/${RST}/"
  fi
  log "FAILED stage '$1' rc=$2 :: ${SPIN_OUT%%$'\n'*}"
}

stage() {      # label cmd...  (background, logged, real progress)
  local label=$1; shift
  (( ABORT )) && return 130
  log "STAGE $((STAGE_DONE + 1))/$STAGE_TOTAL: $label"
  spin_run "$label" "$@"; local rc=$?
  if (( rc != 0 && ABORT )); then printf '  %s%s%s %s - interrupted\n' "$YEL" "$WRN" "$RST" "$label"; return 130; fi
  if (( rc == 0 )); then
    STAGE_DONE=$((STAGE_DONE + 1))
    local pct=$(( STAGE_DONE * 100 / STAGE_TOTAL ))
    printf '  %s%s%s %-34s [%s] %s%3d%%%s\n' "$GRN" "$OK" "$RST" "$label" "$(bar "$pct")" "$WHT" "$pct" "$RST"
    local first=${SPIN_OUT%%$'\n'*}
    [ -n "$first" ] && printf '    %s%s%s\n' "$DIM" "${first:0:$((COLS - 8))}" "$RST"
    return 0
  fi
  show_error "$label" "$rc"
  return 1
}

stage_fg() {   # label cmd...  (interactive, runs in foreground on the tty)
  local label=$1; shift
  (( ABORT )) && return 130
  log "STAGE(fg) $((STAGE_DONE + 1))/$STAGE_TOTAL: $label"
  printf '  %s%s%s %s %s(interactive - live output below)%s\n\n' "$P" "$ARW" "$RST" "$label" "$DIM" "$RST"
  "$@"; local rc=$?
  printf '\n'
  (( rc != 0 && ABORT )) && return 130
  if (( rc == 0 )); then
    STAGE_DONE=$((STAGE_DONE + 1))
    printf '  %s%s%s %-34s [%s] %s100%%%s\n' "$GRN" "$OK" "$RST" "$label" "$(bar 100)" "$WHT" "$RST"
    return 0
  fi
  SPIN_OUT="Module exited with code $rc"
  show_error "$label" "$rc"
  return 1
}

# ----------------------------------------------------------------------------
#  Ctrl+C handling: inside an install / update / uninstall, Ctrl+C cancels THAT operation
#  (background jobs are killed, half-done work is rolled back) instead of killing the installer.
# ----------------------------------------------------------------------------
children_of() { pgrep -P "$1" 2>/dev/null || ps -o pid= --ppid "$1" 2>/dev/null; }
kill_tree() {   # pid [signal]  - the process and everything it started
  local p=$1 s=${2:-TERM} c
  for c in $(children_of "$p"); do kill_tree "$c" "$s"; done
  kill -"$s" "$p" 2>/dev/null
  return 0
}

on_int() {
  if (( IN_OP )); then
    ABORT=1
    [ -n "${SPIN_PID:-}" ] && kill_tree "$SPIN_PID" TERM
    return 0
  fi
  exit 130
}

op_rollback() {   # runs after a Ctrl+C: kills what is left, undoes half-done work, repairs apt, restores the terminal
  trap '' INT                      # a second Ctrl+C must not interrupt the clean-up
  ABORT=0; STAGE_TOTAL=0
  [ -n "${SPIN_PID:-}" ] && { kill_tree "$SPIN_PID" KILL; SPIN_PID=""; }
  printf '\e[?25h'
  { stty sane </dev/tty; } 2>/dev/null
  printf '\n\n  %s%s Ctrl+C - cancelling...%s\n' "$YEL" "$WRN" "$RST"
  local msg=$ABORT_MSG first
  if [ -n "${ROLLBACK_FN:-}" ]; then
    log "Ctrl+C: rollback via $ROLLBACK_FN"
    spin_run "Rolling back changes" "$ROLLBACK_FN"
    first=${SPIN_OUT%%$'\n'*}
    printf '  %s%s%s Half-done changes rolled back\n' "$GRN" "$OK" "$RST"
    [ -n "$first" ] && printf '    %s%s%s\n' "$DIM" "${first:0:$((COLS - 8))}" "$RST"
    [ -n "$msg" ] || msg="Cancelled with Ctrl+C - nothing is left half-installed."
  fi
  if [ "$PM" = apt ]; then   # a killed apt/dpkg can leave packages half-configured and block the next install
    DEBIAN_FRONTEND=noninteractive dpkg --configure -a >>"$LOG_FILE" 2>&1 || true
  fi
  printf '  %s%s %s%s\n' "$YEL" "$WRN" "${msg:-Cancelled with Ctrl+C.}" "$RST"
  trap on_int INT
}

op_call() {   # fn  - runs fn as a cancellable operation. Returns fn's code, or 130 after Ctrl+C (already cleaned up)
  local rc
  ROLLBACK_FN=""; ABORT_MSG=""; ABORT=0; SPIN_PID=""; IN_OP=1
  "$1"; rc=$?
  IN_OP=0
  (( ABORT && rc != 0 )) && rc=130
  (( rc == 130 )) && op_rollback
  ABORT=0
  return "$rc"
}

# ----------------------------------------------------------------------------
#  Environment checks
# ----------------------------------------------------------------------------
detect_pm() {
  if command -v apt-get >/dev/null 2>&1; then PM=apt
  elif command -v dnf >/dev/null 2>&1; then PM=dnf
  elif command -v yum >/dev/null 2>&1; then PM=yum
  else PM=""; return 1; fi
}

chk_env() {
  [ "$(uname -s)" = "Linux" ] || { echo "Unsupported OS: $(uname -s). A Linux VPS is required."; return 1; }
  if [ -n "${TERMUX_VERSION:-}" ] || [[ "${PREFIX:-}" == *com.termux* ]] || [ -d /data/data/com.termux ]; then
    echo "Termux detected - unsupported. Use a Linux VPS (Debian/Ubuntu/RHEL-based)."; return 1
  fi
  [ -n "$PM" ] || { echo "Unsupported distro: apt/dnf/yum not found."; return 1; }
  ( : </dev/tty ) 2>/dev/null || { echo "No interactive terminal (/dev/tty) available."; return 1; }
  (( BASH_VERSINFO[0] >= 4 )) || { echo "Bash 4+ required."; return 1; }
  echo "Linux + $PM"
}

chk_root() {
  [ "$(id -u)" -eq 0 ] || { echo "Root required. Run 'sudo -i' first, then run the command again."; return 1; }
  echo "root"
}

detect_lxc() {
  local v
  if command -v systemd-detect-virt >/dev/null 2>&1; then
    v=$(systemd-detect-virt --container 2>/dev/null || true)
    case $v in lxc|lxc-libvirt) return 0 ;; esac
  fi
  [ -r /run/systemd/container ] && grep -qi '^lxc' /run/systemd/container && return 0
  [ -r /proc/1/environ ] && tr '\0' '\n' </proc/1/environ 2>/dev/null | grep -qi '^container=lxc' && return 0
  [ -r /proc/1/cgroup ] && grep -qE '/lxc[./]|/lxc$' /proc/1/cgroup && return 0
  return 1
}

detect_kvm() {
  local v f
  if command -v systemd-detect-virt >/dev/null 2>&1; then
    v=$(systemd-detect-virt --vm 2>/dev/null || true)
    case $v in kvm|qemu) return 0 ;; esac
  fi
  for f in /sys/class/dmi/id/sys_vendor /sys/class/dmi/id/product_name; do
    [ -r "$f" ] && grep -qiE 'qemu|kvm' "$f" && return 0
  done
  if grep -qw hypervisor /proc/cpuinfo 2>/dev/null && grep -qiE 'qemu|kvm' /proc/cpuinfo 2>/dev/null; then return 0; fi
  [ -c /dev/kvm ] && return 0
  return 1
}

chk_virt() {
  local out=""
  detect_lxc && out+="LXC "
  detect_kvm && out+="KVM "
  [ -n "$out" ] || return 1
  echo "$out"
}

ensure_deps() {
  local need=() c
  for c in curl sha256sum awk grep sed tar df mktemp stty tput head tail cut tr wc; do
    command -v "$c" >/dev/null 2>&1 || need+=("$c")
  done
  if (( ${#need[@]} == 0 )); then echo "all present"; return 0; fi
  log "Missing dependencies: ${need[*]}"
  (
    case $PM in
      apt) apt_update && apt-get install -y curl coreutils gawk grep sed tar ncurses-bin ;;
      dnf) dnf install -y curl coreutils gawk grep sed tar ncurses ;;
      yum) yum install -y curl coreutils gawk grep sed tar ncurses ;;
    esac
  ) >>"$LOG_FILE" 2>&1 || { echo "Package install failed (see log)"; return 1; }
  for c in "${need[@]}"; do command -v "$c" >/dev/null 2>&1 || { echo "Could not install: $c"; return 1; }; done
  echo "installed: ${need[*]}"
}

chk_net() {
  curl --proto '=https' --tlsv1.2 -fsS --connect-timeout 6 --max-time 12 -o /dev/null https://github.com 2>/dev/null \
    && echo "online" || { echo "no internet access"; return 1; }
}

init_log() {
  mkdir -p "$LOG_DIR" 2>/dev/null && chmod 750 "$LOG_DIR" 2>/dev/null
  LOG_FILE="$LOG_DIR/install-$(date +%Y%m%d-%H%M%S).log"
  : >"$LOG_FILE" 2>/dev/null || LOG_FILE="$TMP/install.log"
  chmod 640 "$LOG_FILE" 2>/dev/null
  log "MineFlareX v$MFX_VERSION started on $(uname -srm)"
}

# ----------------------------------------------------------------------------
#  Loading screen (full screen, real progress)
# ----------------------------------------------------------------------------
spl_line() {   # row visible_len colored_text   (centered, full-line repaint)
  local pad=$(( (COLS - $2) / 2 ))
  (( pad < 0 )) && pad=0
  printf '\e[%d;1H\e[2K%*s%s%s' "$1" "$pad" '' "$3" "$RST"
}

spl_bar() {    # pct
  local pct=$1 bw=$(( COLS - 14 )) f
  (( bw > 48 )) && bw=48; (( bw < 16 )) && bw=16
  f=$(( pct * bw / 100 ))
  spl_line "$SPL_BAR" $(( bw + 5 )) "$(printf '%s %s%3d%%%s' "$(bar "$pct" "$bw")" "$WHT$BLD" "$pct" "$RST")"
}

spl_bar_to() { # target pct (smooth animation)
  local t=$1
  while (( SPL_PCT < t )); do
    SPL_PCT=$(( SPL_PCT + 2 )); (( SPL_PCT > t )) && SPL_PCT=$t
    spl_bar "$SPL_PCT"; sleep 0.012
  done
}

spl_status() { # glyph text
  spl_line "$SPL_STAT" $(( ${#2} + 2 )) "${P}${BLD}$1${RST} ${WHT}$2${RST}"
}

spl_check() {  # rc label detail
  local rc=$1 label=$2 detail=$3 bw=$(( COLS - 6 )) col mark c lab room
  (( bw > 58 )) && bw=58
  col=$(( (COLS - bw) / 2 + 1 )); (( col < 1 )) && col=1
  if (( rc == 0 )); then mark=$OK; c=$GRN
  elif (( BOOT_SOFT )); then mark=$WRN; c=$YEL
  else mark=$BAD; c=$RED; fi
  printf -v lab '%-26s' "$label"
  room=$(( bw - ${#mark} - 1 - 26 - 1 )); (( room < 0 )) && room=0
  detail=${detail:0:$room}
  printf '\e[%d;1H\e[2K\e[%d;%dH%s%s%s %s%s%s %s%s%s' \
    "$(( SPL_CHK + SPL_N ))" "$(( SPL_CHK + SPL_N ))" "$col" \
    "$c" "$mark" "$RST" "$WHT" "$lab" "$RST" "$DIM" "$detail" "$RST"
  SPL_N=$(( SPL_N + 1 ))
}

logo_shine() {   # x [visible_columns]   (white highlight sweeping over the gradient logo)
  local x=$1 lim=${2:-9999} r line n i c out d
  for (( r = 0; r < LOGO_H; r++ )); do
    line=${LOGO_RAW[r]}; n=${#line}; out="$BLD"
    for (( i = 0; i < n; i++ )); do
      c=${line:i:1}
      if [ "$c" = " " ] || (( i >= lim )); then out+=" "; continue; fi
      d=$(( i - x )); (( d < 0 )) && d=$(( -d ))
      if (( d <= 2 )); then out+="${WHT}${c}"; else out+="${SH[$(( i * 5 / n ))]}${c}"; fi
    done
    spl_line $(( LOGO_ROW + r )) "$LOGO_W" "${out}${RST}"
  done
}

spl_type() {   # row text color   (typewriter, centered on its final width)
  local row=$1 t=$2 c=$3 col i
  col=$(( (COLS - ${#t}) / 2 + 1 )); (( col < 1 )) && col=1
  for (( i = 1; i <= ${#t}; i++ )); do
    printf '\e[%d;%dH%s%s%s' "$row" "$col" "$c" "${t:0:i}" "$RST"; sleep 0.011
  done
}

spl_grow() {   # row width   (gradient ruler that draws itself)
  local row=$1 w=$2 col i
  col=$(( (COLS - w) / 2 + 1 )); (( col < 1 )) && col=1
  for (( i = 0; i < w; i++ )); do
    printf '\e[%d;%dH%s%s%s' "$row" "$(( col + i ))" "${SH[$(( i * 5 / w ))]}" "$H" "$RST"; sleep 0.006
  done
}

splash_init() {
  local L=$LOGO_H total r i v rw
  (( COLS < LOGO_W + 4 )) && L=1
  total=$(( L + 12 ))
  r=$(( (ROWS - total) / 2 + 1 )); (( r < 1 )) && r=1
  clear_screen 0
  printf '\e[?25l'
  if (( L == LOGO_H )); then
    if (( UTF )); then
      LOGO_ROW=$r
      for (( i = 2; i <= LOGO_W + 2; i += 2 )); do logo_shine -99 "$i"; sleep 0.012; done   # reveal left -> right
      for (( i = -3; i < LOGO_W + 4; i += 2 )); do logo_shine "$i"; sleep 0.009; done        # shine sweep
      logo_shine 9999
    else
      for (( i = 0; i < L; i++ )); do spl_line $(( r + i )) "$LOGO_W" "${LOGO[i]}${RST}"; sleep 0.07; done
    fi
  else
    spl_line "$r" 19 "${P}${BLD}M I N E F L A R E X${RST}"
  fi
  r=$(( r + L + 1 ))
  spl_type "$r" "ADVANCED VPS & HOSTING MANAGEMENT" "${WHT}${BLD}"
  v="v$MFX_VERSION  ·  install.axzahost.fun"
  spl_line $(( r + 1 )) "${#v}" "${DIM}${v}${RST}"
  rw=$(( COLS - 8 )); (( rw > 40 )) && rw=40; (( rw < 12 )) && rw=12
  spl_grow $(( r + 2 )) "$rw"
  SPL_BAR=$(( r + 3 )); SPL_STAT=$(( r + 4 )); SPL_CHK=$(( r + 6 ))
  SPL_PCT=0; SPL_N=0
  spl_bar 0
}

boot_step() {  # label cmd...   (runs in background, spinner + real progress)
  local label=$1; shift
  local outf pid i=0 frames=0 rc first
  outf=$(mktemp "$TMP/out.XXXXXX")
  "$@" >"$outf" 2>>"$LOG_FILE" &
  pid=$!
  while kill -0 "$pid" 2>/dev/null || (( frames < 6 )); do
    spl_status "${SPIN[i % ${#SPIN[@]}]}" "$label"
    i=$(( i + 1 )); frames=$(( frames + 1 )); sleep 0.07
  done
  wait "$pid"; rc=$?
  SPIN_OUT=$(<"$outf"); rm -f "$outf"
  first=${SPIN_OUT%%$'\n'*}
  log "boot '$label' rc=$rc ${first}"
  if (( rc != 0 && BOOT_SOFT )); then first="offline"; fi
  spl_check "$rc" "$label" "$first"
  BOOT_DONE=$(( BOOT_DONE + 1 ))
  spl_bar_to $(( BOOT_DONE * 100 / BOOT_TOTAL ))
  return "$rc"
}

chk_sys() { ( . /etc/os-release 2>/dev/null; echo "${PRETTY_NAME:-Linux} ($(uname -m))" ); }

boot_fail() {
  leave_fullscreen
  printf '\n  %s%sERROR:%s %s\n\n' "$RED" "$BLD" $'\e[0m' "$1"
  log "BOOT FAIL: $1"
  exit 1
}

boot() {
  BOOT_TOTAL=5; BOOT_DONE=0
  splash_init
  boot_step "Checking environment"     chk_env  || boot_fail "$SPIN_OUT"
  boot_step "Checking root permission" chk_root || boot_fail "$SPIN_OUT"
  init_log
  # Virtualization is detected silently (info only - never an error, never shown)
  VIRT=""
  detect_lxc && VIRT="lxc"
  detect_kvm && VIRT+="${VIRT:++}kvm"
  VIRT_LABEL="${VIRT^^}"
  log "Virtualization (info only): ${VIRT:-none}"
  boot_step "Detecting system"         chk_sys  || true
  boot_step "Checking dependencies"    ensure_deps || boot_fail "$SPIN_OUT"
  BOOT_SOFT=1
  boot_step "Checking network"         chk_net  || log "network check failed - downloads may fail later"
  BOOT_SOFT=0
  spl_line "$SPL_STAT" $(( ${#OK} + 1 + 14 )) "${GRN}${BLD}${OK}${RST} ${WHT}${BLD}Ready - let's go!${RST}"
  sleep 0.7
  printf '\e[?25h'
}

# ----------------------------------------------------------------------------
#  Download / validation primitives (HTTPS only)
# ----------------------------------------------------------------------------
preflight() {  # url
  local avail
  avail=$(df -Pk / | awk 'NR==2{print $4}')
  (( avail >= 1048576 )) || { echo "Low disk space: $((avail / 1024)) MB free (need 1024 MB)"; return 1; }
  if [ -f "$1" ]; then echo "disk $((avail / 1024)) MB free, local file ok"; return 0; fi
  if [ "$1" = "$PANEL_ZIP_URL" ] && [ -f /root/minepanel.zip ] \
     && ! curl -fsS --connect-timeout 5 -o /dev/null -I "$1" 2>/dev/null; then
    echo "disk $((avail / 1024)) MB free, using /root/minepanel.zip"; return 0
  fi
  curl --proto '=https' --proto-redir '=https' --tlsv1.2 -fsSL --connect-timeout 8 --max-time 20 \
       -r 0-1023 -o /dev/null "$1" || { echo "Cannot reach source: $1 (tip: put minepanel.zip in /root)"; return 1; }
  echo "disk $((avail / 1024)) MB free, source reachable"
}

validate_script() {
  local f=$1 size first err re='^#!.*(bash|sh)'
  [ -s "$f" ] || { echo "Downloaded file is empty"; return 1; }
  size=$(wc -c <"$f" | tr -d ' ')
  (( size <= 2097152 )) || { echo "Script too large (${size} bytes)"; return 1; }
  first=$(head -n1 "$f" | tr -d '\r')
  [[ $first =~ $re ]] || { echo "Missing shell shebang (got: ${first:0:40})"; return 1; }
  if grep -qiE '<(!doctype|html|head|body)' "$f"; then echo "File looks like HTML, not a script"; return 1; fi
  if ! err=$(bash -n "$f" 2>&1); then echo "Syntax check failed: ${err%%$'\n'*}"; return 1; fi
  echo "valid script, ${size} bytes, sha256 $(sha256sum "$f" | cut -c1-12)..."
}

mark_installed() { mkdir -p "$STATE_DIR" && printf '%s installed %s\n' "$(date '+%F %T')" "$1" >>"$STATE_DIR/$1.installed"; }

ensure_git() {
  if command -v git >/dev/null 2>&1; then echo "git $(git --version | awk '{print $3}')"; return 0; fi
  (
    case $PM in
      apt) apt_update && apt-get install -y git ;;
      dnf) dnf install -y git ;;
      yum) yum install -y git ;;
    esac
  ) >>"$LOG_FILE" 2>&1 || { echo "git installation failed (see log)"; return 1; }
  command -v git >/dev/null 2>&1 || { echo "git still missing after install"; return 1; }
  echo "git installed"
}

git_fetch_repo() {  # repo dir  (clone if absent, fast-forward pull if it is already a git checkout)
  local repo=$1 dir=$2
  [[ $repo == https://* ]] || { echo "Refusing non-HTTPS repo: $repo"; return 1; }
  if [ -d "$dir/.git" ]; then
    git -C "$dir" pull --ff-only >>"$LOG_FILE" 2>&1 || { echo "git pull failed (local changes?) in $dir"; return 1; }
  elif [ -e "$dir" ]; then
    echo "$dir exists and is not a git checkout - not touching it"; return 1
  else
    mkdir -p "$(dirname "$dir")"
    GIT_TERMINAL_PROMPT=0 git clone --depth 1 "$repo" "$dir" >>"$LOG_FILE" 2>&1 \
      || { echo "git clone failed (repo private or unreachable?): $repo"; return 1; }
  fi
  echo "commit $(git -C "$dir" rev-parse --short HEAD 2>/dev/null)"
}

run_bot_installer() {
  # The bot's own install.sh draws white text (1;37m): temporarily make it green, then restore the file
  local rc
  ( cd "$BOT_DIR" && sed -i 's/\\033\[1;37m/\\033[0;32m/g' install.sh )
  ( cd "$BOT_DIR" && chmod +x install.sh && env MFX_VIRT="$VIRT" MFX_LOG="$LOG_FILE" MFX_COLOR="$THEME_MODE" FORCE_COLOR=1 CLICOLOR_FORCE=1 ./install.sh </dev/tty )
  rc=$?
  ( cd "$BOT_DIR" && git checkout -- install.sh 2>/dev/null )
  return "$rc"
}

# ----------------------------------------------------------------------------
#  Removal helpers (used by every Uninstall and by the Ctrl+C rollbacks)
# ----------------------------------------------------------------------------
app_stop_units() {   # dir : stop + delete every systemd service that points into dir
  local dir=$1 f u n=0
  for f in /etc/systemd/system/*.service; do
    [ -f "$f" ] || continue
    grep -qF -- "$dir" "$f" 2>/dev/null || continue
    u=$(basename "$f")
    systemctl stop "$u" >>"$LOG_FILE" 2>&1 || true
    systemctl disable "$u" >>"$LOG_FILE" 2>&1 || true
    rm -f "$f"; n=$((n + 1)); log "removed unit $u"
  done
  (( n )) && systemctl daemon-reload >>"$LOG_FILE" 2>&1
  return 0
}

app_clean_cron() {   # dir : drop cron lines that mention dir
  command -v crontab >/dev/null 2>&1 || return 0
  crontab -l 2>/dev/null | grep -qF -- "$1" || return 0
  crontab -l 2>/dev/null | grep -vF -- "$1" | crontab - >>"$LOG_FILE" 2>&1 || true
}

app_kill_procs() {   # dir : stop every process that runs from dir (cwd inside it, or dir in its command line)
  local dir=$1 sig p pid c a q anc=" $$ ${BASHPID:-0} " hit
  q=$$
  while [ "${q:-0}" -gt 1 ]; do      # never touch ourselves or the shell that started us
    q=$(awk '/^PPid:/{print $2}' "/proc/$q/status" 2>/dev/null); [ -n "$q" ] || break
    anc+="$q "
  done
  for sig in TERM KILL; do
    hit=0
    for p in /proc/[0-9]*; do
      pid=${p#/proc/}
      case $anc in *" $pid "*) continue ;; esac
      c=$(readlink "$p/cwd" 2>/dev/null); a=$(tr '\0' ' ' <"$p/cmdline" 2>/dev/null)
      if [[ $c == "$dir" || $c == "$dir"/* || $a == *"$dir"* ]]; then kill -"$sig" "$pid" 2>/dev/null && hit=1; fi
    done
    (( hit )) || break
    [ "$sig" = TERM ] && sleep 2
  done
  return 0
}

app_stop() { app_stop_units "$1"; app_clean_cron "$1"; app_kill_procs "$1"; echo "services, cron jobs and processes stopped"; }

app_remove_dir() {   # dir : delete it completely (with a safety guard against dangerous paths)
  local d=${1%/}
  cd / 2>/dev/null
  case $d in ""|/|/opt|/usr|/usr/local|/var|/var/lib|/etc|/home|/root|/srv|/mnt|/tmp|/bin|/sbin|/lib|/boot) echo "refusing to delete '$d'"; return 1 ;; esac
  [[ $d =~ ^/[^/]+/[^/]+ ]] || { echo "refusing to delete '$d'"; return 1; }
  [ -e "$d" ] || { echo "$d already gone"; return 0; }
  rm -rf -- "$d"
  [ -e "$d" ] && { echo "could not delete $d"; return 1; }
  echo "deleted $d"
}

uni_leftovers() {   # key : state marker, optional old backups, empty install root
  rm -f "$STATE_DIR/$1.installed"
  (( UNI_BACKUPS )) && rm -f "$STATE_DIR/$1"-backup-*.tar.gz
  [ "$1" = mine-panel ] && rm -f "$STATE_DIR/panel-last-backup"
  rmdir "$INSTALL_ROOT" 2>/dev/null
  echo "leftovers cleaned"
  return 0
}

# --- rollbacks (set as ROLLBACK_FN by an operation; they run after Ctrl+C) ---
rb_fresh_bot()  { app_stop "$BOT_DIR";  app_remove_dir "$BOT_DIR";  rm -f "$STATE_DIR/bvm-bot.installed";   rmdir "$INSTALL_ROOT" 2>/dev/null; return 0; }
rb_fresh_bvmp() { app_stop "$BVMP_DIR"; app_remove_dir "$BVMP_DIR"; rm -f "$STATE_DIR/bvm-panel.installed"; rmdir "$INSTALL_ROOT" 2>/dev/null; return 0; }

rb_restore_backup() {   # reinstall was cancelled: put the old folder (RB_DIR) back from its backup (RB_BACKUP)
  [ -n "$RB_BACKUP" ] && [ -n "$RB_DIR" ] || return 0
  if [ -f "$RB_BACKUP" ] && tar -tzf "$RB_BACKUP" >/dev/null 2>&1; then
    app_kill_procs "$RB_DIR"
    rm -rf "${RB_DIR:?}"
    tar -xzf "$RB_BACKUP" -C "$(dirname "$RB_DIR")" || { echo "restore failed - backup kept: $RB_BACKUP"; return 1; }
    rm -f "$RB_BACKUP"
    echo "old copy restored"
  else
    rm -f "$RB_BACKUP"; echo "old copy was not touched"
  fi
}

rb_tmp_user() {   # a user that was only half-created/changed must not stay behind (it could be an admin)
  [ -n "$RB_TMAIL" ] || return 0
  panel_installed && mp_users_run delete "$RB_TMAIL" >/dev/null 2>&1
  echo "temporary account removed"
  return 0
}

# ----------------------------------------------------------------------------
#  Generic module menu engine
# ----------------------------------------------------------------------------
draw_module_menu() {
  header_small "$CUR_TITLE"
  local l
  for l in "${CUR_INFO[@]}"; do box_row "$l" "$DIM"; done
  box_sep
  box_kv "[1]" "Start Install"  "Begin installation"
  box_kv "[2]" "View Log"       "Show recent log lines"
  [ -n "$CUR_UPD" ] && box_kv "[3]" "Update"     "Update to the latest version (data is kept)"
  [ -n "$CUR_REI" ] && box_kv "[4]" "Reinstall"  "Remove and install again from scratch"
  [ -n "$CUR_USR" ] && box_kv "[5]" "${CUR_USR_L:-Users}"      "${CUR_USR_D:-Create / delete / view / reset password}"
  [ -n "$CUR_UNI" ] && box_kv "[6]" "Uninstall"  "Remove everything (cannot be undone)"
  [ -n "${CUR_CTL:-}" ] && box_kv "[7]" "Panel Control" "Start / stop / restart"
  box_kv "[B]" "Back"           "Back to Main Menu"
  box_kv "[0]" "Exit"           ""
  box_bot
  [ -n "$MSG" ] && printf '\n%*s%s%s%s\n' "$PAD" '' "$RED" "$MSG" "$RST"
  printf '\n%*s%sSelect option:%s ' "$PAD" '' "$P$BLD" "$RST"
}

confirm_install() {
  REDRAW=""
  header_small "$CUR_TITLE - CONFIRM"
  local l
  for l in "${CUR_INFO[@]}"; do box_row "$l" "$WHT"; done
  box_sep
  box_row "Log file: $LOG_FILE" "$DIM"
  box_bot
  ask_yn "Proceed with installation of $CUR_TITLE?"
}

celebrate() {   # short sparkle burst on success
  (( UTF )) || return 0
  local i k line
  local sp=('✦' '✧' '★' '✺' '✹' '·')
  printf '\e[?25l'
  for i in 1 2 3 4 5 6; do
    line=""
    for (( k = 0; k < W - 2; k++ )); do
      if (( RANDOM % 7 == 0 )); then line+="${SH[RANDOM % 5]}${sp[RANDOM % 6]}"; else line+=" "; fi
    done
    printf '\r%*s%s%s' "$PAD" '' "$line" "$RST"; sleep 0.09
  done
  printf '\r\e[K\e[?25h'
}

run_op() {   # kind(install|update|reinstall|uninstall) fn
  local kind=$1 fn=$2 hdr rc what
  REDRAW=""
  case $kind in install) hdr=INSTALLING ;; update) hdr=UPDATE ;; reinstall) hdr=REINSTALL ;; *) hdr=UNINSTALL ;; esac
  header_small "$CUR_TITLE - $hdr"
  box_row "Log: $LOG_FILE" "$DIM"
  box_bot
  log "=== BEGIN $CUR_KEY $kind ==="
  op_call "$fn"; rc=$?
  log "=== END $CUR_KEY $kind rc=$rc ==="
  printf '\n'
  case $rc in
    0) case $kind in
         install)   celebrate; box_top; box_center "$( (( UTF )) && printf "★ INSTALLATION COMPLETE ★" || printf "INSTALLATION COMPLETE")" "$GRN$BLD"; box_center "$CUR_TITLE installed successfully" "$WHT" ;;
         update)    box_top; box_center "UPDATE COMPLETE" "$GRN$BLD"; box_center "$CUR_TITLE is up to date. Your data was kept." "$WHT" ;;
         reinstall) celebrate; box_top; box_center "REINSTALL COMPLETE" "$GRN$BLD"; box_center "$CUR_TITLE was reinstalled successfully" "$WHT" ;;
         *)         box_top; box_center "UNINSTALL COMPLETE" "$GRN$BLD"; box_center "$CUR_TITLE was removed completely" "$WHT" ;;
       esac
       box_row "Log: $LOG_FILE" "$DIM"; box_bot ;;
    2) printf '  %s%s Cancelled - nothing was changed.%s\n' "$YEL" "$WRN" "$RST" ;;
    130) ;;   # Ctrl+C: op_call already cleaned up and explained what happened
    *) case $kind in
         install)   what="INSTALLATION FAILED - see details above." ;;
         update)    what="UPDATE FAILED - see details above. Your data is untouched." ;;
         reinstall) what="REINSTALL FAILED - see details above." ;;
         *)         what="UNINSTALL FAILED - see details above. Run Uninstall again to finish." ;;
       esac
       printf '  %s%s%s\n  Log: %s\n' "$RED" "$what" "$RST" "$LOG_FILE" ;;
  esac
  press_any_key
}
run_install()   { run_op install   "$CUR_FN"; }
run_update()    { run_op update    "$CUR_UPD"; }
run_reinstall() { run_op reinstall "$CUR_REI"; }
run_uninstall() { run_op uninstall "$CUR_UNI"; }

view_log() {
  REDRAW=""
  header_small "INSTALLATION LOG"
  box_bot
  printf '\n'
  tail -n 25 "$LOG_FILE" 2>/dev/null | cut -c1-$((COLS - 4)) | sed 's/^/  /'
  press_any_key
}

do_exit() {
  leave_fullscreen
  printf '\n  %s%sThanks for using MineFlareX%s\n  Log: %s\n\n' "$P" "$BLD" $'\e[0m' "$LOG_FILE"
  exit 0
}



module_menu() {  # key title install_fn [update_fn] [reinstall_fn] [users_fn] [uninstall_fn]  (CUR_INFO set by caller)
  CUR_KEY=$1; CUR_TITLE=$2; CUR_FN=$3; CUR_UPD=${4:-}; CUR_REI=${5:-}; CUR_USR=${6:-}; CUR_UNI=${7:-}; CUR_CTL=${8:-}; MSG=""
  local first=1
  while true; do
    REDRAW=draw_module_menu
    if (( first )); then draw_anim draw_module_menu; first=0; else draw_module_menu; fi
    read_key || exit 0
    MSG=""
    case $KEY in
      1) confirm_install && run_install ;;
      2) view_log ;;
      3) if [ -n "$CUR_UPD" ]; then run_update; else MSG="Invalid option '3'. Use the numbers shown, B or 0."; fi ;;
      4) if [ -n "$CUR_REI" ]; then run_reinstall; else MSG="Invalid option '4'. Use the numbers shown, B or 0."; fi ;;
      5) if [ -n "$CUR_USR" ]; then "$CUR_USR"; else MSG="Invalid option '5'. Use the numbers shown, B or 0."; fi ;;
      6) if [ -n "$CUR_UNI" ]; then run_uninstall; else MSG="Invalid option '6'. Use the numbers shown, B or 0."; fi ;;
      7) if [ -n "$CUR_CTL" ]; then "$CUR_CTL"; else MSG="Invalid option '7'. Use the numbers shown, B or 0."; fi ;;
      b|B) return 0 ;;
      0|q|Q) do_exit ;;
      $'\e') drain_esc; MSG="Invalid input. Use the numbers shown, B or 0." ;;
      "") MSG="Please press a number shown, B or 0." ;;
      *) MSG="Invalid option '${KEY//[^[:print:]]/?}'. Use the numbers shown, B or 0." ;;
    esac
  done
}

# ============================================================================
#  MODULE 1: BVM VPS BOT  (git clone -> install.sh)
# ============================================================================
install_bvm_bot() {
  STAGE_TOTAL=5; STAGE_DONE=0
  if [ -e "$BOT_DIR" ]; then
    printf '  %s%s%s Existing copy found: %s\n' "$YEL" "$WRN" "$RST" "$BOT_DIR"
    ask_yn "Update it (git pull) and re-run its install.sh? Existing files may change." || return 2
    ABORT_MSG="Update cancelled - run Update again to finish it. Your data was kept."
  else
    ROLLBACK_FN=rb_fresh_bot     # nothing existed before: Ctrl+C removes the half-done copy again
  fi
  printf '\n'
  stage "Preflight: disk & network" preflight "https://github.com" || return 1
  stage "Checking git" ensure_git || return 1
  stage "Fetching Bvm-v1bot repository" git_fetch_repo "$BOT_REPO" "$BOT_DIR" || return 1
  stage "Validating install.sh" validate_script "$BOT_DIR/install.sh" || return 1
  stage_fg "Running install.sh" run_bot_installer || return 1
  mark_installed bvm-bot
  return 0
}
update_bvm_bot() {
  STAGE_TOTAL=5; STAGE_DONE=0
  if [ ! -d "$BOT_DIR/.git" ]; then
    printf '  %s%s%s BVM VPS BOT is not installed yet. Use [1] Start Install first.\n' "$YEL" "$WRN" "$RST"; return 1
  fi
  printf '  %sThe latest code is pulled (git pull); your bot data and config files are kept.%s\n' "$DIM" "$RST"
  printf '  %sIts install.sh runs again to apply the update.%s\n\n' "$DIM" "$RST"
  ask_yn "Update BVM VPS BOT now?" || return 2
  ABORT_MSG="Update cancelled - run Update again to finish it. Your data was kept."
  printf '\n'
  stage "Preflight: disk & network" preflight "https://github.com" || return 1
  stage "Checking git" ensure_git || return 1
  stage "Pulling latest Bvm-v1bot code" git_fetch_repo "$BOT_REPO" "$BOT_DIR" || return 1
  stage "Validating install.sh" validate_script "$BOT_DIR/install.sh" || return 1
  stage_fg "Running install.sh (apply update)" run_bot_installer || return 1
  mark_installed bvm-bot
  return 0
}
bvm_remove_copy() {   # backup ($1) the old folder (config/data may live in it), then delete it
  [ -d "$BOT_DIR" ] || { echo "no old copy found"; return 0; }
  local b=$1
  mkdir -p "$STATE_DIR" || return 1
  tar -czf "$b" -C "$(dirname "$BOT_DIR")" "$(basename "$BOT_DIR")" 2>>"$LOG_FILE" || { rm -f "$b"; echo "backup failed - nothing was deleted"; return 1; }
  chmod 600 "$b"
  rm -rf "${BOT_DIR:?}" || return 1
  echo "old copy removed, backup: $b"
}
reinstall_bvm_bot() {
  STAGE_TOTAL=6; STAGE_DONE=0
  printf '  %sThis deletes %s, downloads the bot fresh and runs its install.sh again.%s\n' "$DIM" "$BOT_DIR" "$RST"
  printf '  %sA backup of the old folder is saved in %s first.%s\n\n' "$DIM" "$STATE_DIR" "$RST"
  ask_yn "Reinstall BVM VPS BOT now?" || return 2
  printf '\n'
  stage "Preflight: disk & network" preflight "https://github.com" || return 1
  stage "Checking git" ensure_git || return 1
  RB_DIR=$BOT_DIR; RB_BACKUP="$STATE_DIR/bvm-bot-backup-$(date +%Y%m%d-%H%M%S).tar.gz"
  ROLLBACK_FN=rb_restore_backup   # Ctrl+C from here on puts the old copy back
  ABORT_MSG="Reinstall cancelled - your old copy was restored from the backup."
  stage "Removing old copy (with backup)" bvm_remove_copy "$RB_BACKUP" || return 1
  stage "Fetching Bvm-v1bot repository" git_fetch_repo "$BOT_REPO" "$BOT_DIR" || return 1
  stage "Validating install.sh" validate_script "$BOT_DIR/install.sh" || return 1
  stage_fg "Running install.sh" run_bot_installer || return 1
  mark_installed bvm-bot
  return 0
}
uninstall_bvm_bot() {
  STAGE_TOTAL=3; STAGE_DONE=0
  ABORT_MSG="Uninstall was interrupted - run Uninstall again to finish."
  if [ ! -e "$BOT_DIR" ] && [ ! -f "$STATE_DIR/bvm-bot.installed" ]; then
    printf '  %s%s%s BVM VPS BOT is not installed - nothing to remove.\n' "$YEL" "$WRN" "$RST"; return 1
  fi
  printf '  %sThis stops the bot and DELETES %s with all its config and data.%s\n' "$DIM" "$BOT_DIR" "$RST"
  printf '  %sVPS/containers it created and system packages its installer added are not touched.%s\n\n' "$DIM" "$RST"
  ask_yn "Uninstall BVM VPS BOT now?" || return 2
  ask_yn "Are you sure? Everything of the bot is lost forever." || return 2
  if ask_yn "Also delete its old backups in $STATE_DIR?"; then UNI_BACKUPS=1; else UNI_BACKUPS=0; fi
  printf '\n'
  stage "Stopping bot (services, processes)" app_stop "$BOT_DIR" || return 1
  stage "Deleting bot files and data" app_remove_dir "$BOT_DIR" || return 1
  stage "Cleaning leftovers" uni_leftovers bvm-bot || return 1
  return 0
}
module_bvm_bot() {
  CUR_INFO=("BVM VPS bot (Discord)"
            "Repo   : github.com/mineflarex-collab/Bvm-v1bot"
            "Steps  : git clone, validate, run install.sh"
            "Update : [3] pulls the latest code and re-applies it"
            "Reinst : [4] fresh copy (old folder is backed up)"
            "Uninst : [6] removes the bot completely"
            "Needs  : root, git (auto-installed), internet")
  module_menu bvm-bot "BVM VPS BOT" install_bvm_bot update_bvm_bot reinstall_bvm_bot "" uninstall_bvm_bot
}

# ============================================================================
#  MODULE BVM PANEL  (zip download -> install.sh)
# ============================================================================
bvmp_installed() { [ -f "$BVMP_DIR/install.sh" ]; }
bvmp_fetch_zip() {  # download bvmpanel.zip -> $BVMP_DIR (HTTPS only; files are overlaid, so config/data already there are kept)
  [[ $BVMP_ZIP_URL == https://* ]] || { echo "Refusing non-HTTPS zip URL: $BVMP_ZIP_URL"; return 1; }
  command -v unzip >/dev/null 2>&1 || { apt_update; apt-get install -y unzip >>"$LOG_FILE" 2>&1; }
  command -v unzip >/dev/null 2>&1 || { echo "unzip could not be installed (see log)"; return 1; }
  local tmp z src
  tmp=$(mktemp -d) || return 1
  z="$tmp/bvmpanel.zip"
  curl --proto '=https' --proto-redir '=https' --tlsv1.2 -fsSL --connect-timeout 10 --max-time 180 -o "$z" "$BVMP_ZIP_URL" \
    || { rm -rf "$tmp"; echo "Cannot download $BVMP_ZIP_URL"; return 1; }
  unzip -tq "$z" >/dev/null 2>&1 || { rm -rf "$tmp"; echo "Downloaded file is not a valid zip (wrong link?)"; return 1; }
  unzip -q "$z" -d "$tmp/x" || { rm -rf "$tmp"; echo "unzip failed"; return 1; }
  src="$tmp/x"
  if [ ! -f "$src/install.sh" ] && [ "$(find "$src" -mindepth 1 -maxdepth 1 | wc -l)" = 1 ]; then
    src=$(find "$src" -mindepth 1 -maxdepth 1 -type d | head -n1)
  fi
  [ -f "$src/install.sh" ] || { rm -rf "$tmp"; echo "install.sh not found in the zip root"; return 1; }
  mkdir -p "$BVMP_DIR" && cp -a "$src"/. "$BVMP_DIR"/ || { rm -rf "$tmp"; echo "copy failed"; return 1; }
  rm -rf "$tmp"
  echo "zip ok, $(find "$BVMP_DIR" -type f | wc -l) files"
}
run_bvmp_installer() {
  local rc
  ( cd "$BVMP_DIR" && chmod +x install.sh && env MFX_VIRT="$VIRT" MFX_LOG="$LOG_FILE" MFX_COLOR="$THEME_MODE" FORCE_COLOR=1 CLICOLOR_FORCE=1 ./install.sh </dev/tty )
  rc=$?
  return "$rc"
}
install_bvm_panel() {
  STAGE_TOTAL=4; STAGE_DONE=0
  if [ -e "$BVMP_DIR" ]; then
    printf '  %s%s%s Existing copy found: %s\n' "$YEL" "$WRN" "$RST" "$BVMP_DIR"
    ask_yn "Update it from the zip and re-run its install.sh? Existing files may change." || return 2
    ABORT_MSG="Update cancelled - run Update again to finish it. Your data was kept."
  else
    ROLLBACK_FN=rb_fresh_bvmp    # nothing existed before: Ctrl+C removes the half-done copy again
  fi
  printf '\n'
  stage "Preflight: disk & network" preflight "$BVMP_ZIP_URL" || return 1
  stage "Downloading BVM Panel (zip)" bvmp_fetch_zip || return 1
  stage "Validating install.sh" validate_script "$BVMP_DIR/install.sh" || return 1
  stage_fg "Running install.sh" run_bvmp_installer || return 1
  mark_installed bvm-panel
  return 0
}
update_bvm_panel() {
  STAGE_TOTAL=4; STAGE_DONE=0
  if ! bvmp_installed; then
    printf '  %s%s%s BVM PANEL is not installed yet. Use [1] Start Install first.\n' "$YEL" "$WRN" "$RST"; return 1
  fi
  printf '  %sThe latest zip is downloaded; your panel data and config files are kept.%s\n\n' "$DIM" "$RST"
  ask_yn "Update BVM PANEL now?" || return 2
  ABORT_MSG="Update cancelled - run Update again to finish it. Your data was kept."
  printf '\n'
  stage "Preflight: disk & network" preflight "$BVMP_ZIP_URL" || return 1
  stage "Downloading latest BVM Panel (zip)" bvmp_fetch_zip || return 1
  stage "Validating install.sh" validate_script "$BVMP_DIR/install.sh" || return 1
  stage_fg "Running install.sh (apply update)" run_bvmp_installer || return 1
  mark_installed bvm-panel
  return 0
}
bvmp_remove_copy() {   # backup ($1) the old folder, then delete it
  [ -d "$BVMP_DIR" ] || { echo "no old copy found"; return 0; }
  local b=$1
  mkdir -p "$STATE_DIR" || return 1
  tar -czf "$b" -C "$(dirname "$BVMP_DIR")" "$(basename "$BVMP_DIR")" 2>>"$LOG_FILE" || { rm -f "$b"; echo "backup failed - nothing was deleted"; return 1; }
  chmod 600 "$b"
  rm -rf "${BVMP_DIR:?}" || return 1
  echo "old copy removed, backup: $b"
}
reinstall_bvm_panel() {
  STAGE_TOTAL=5; STAGE_DONE=0
  printf '  %sThis deletes %s, downloads the zip fresh and runs its install.sh again.%s\n' "$DIM" "$BVMP_DIR" "$RST"
  printf '  %sA backup of the old folder is saved in %s first.%s\n\n' "$DIM" "$STATE_DIR" "$RST"
  ask_yn "Reinstall BVM PANEL now?" || return 2
  printf '\n'
  stage "Preflight: disk & network" preflight "$BVMP_ZIP_URL" || return 1
  RB_DIR=$BVMP_DIR; RB_BACKUP="$STATE_DIR/bvm-panel-backup-$(date +%Y%m%d-%H%M%S).tar.gz"
  ROLLBACK_FN=rb_restore_backup   # Ctrl+C from here on puts the old copy back
  ABORT_MSG="Reinstall cancelled - your old copy was restored from the backup."
  stage "Removing old copy (with backup)" bvmp_remove_copy "$RB_BACKUP" || return 1
  stage "Downloading BVM Panel (zip)" bvmp_fetch_zip || return 1
  stage "Validating install.sh" validate_script "$BVMP_DIR/install.sh" || return 1
  stage_fg "Running install.sh" run_bvmp_installer || return 1
  mark_installed bvm-panel
  return 0
}
uninstall_bvm_panel() {
  STAGE_TOTAL=3; STAGE_DONE=0
  ABORT_MSG="Uninstall was interrupted - run Uninstall again to finish."
  if [ ! -e "$BVMP_DIR" ] && [ ! -f "$STATE_DIR/bvm-panel.installed" ]; then
    printf '  %s%s%s BVM PANEL is not installed - nothing to remove.\n' "$YEL" "$WRN" "$RST"; return 1
  fi
  printf '  %sThis stops the panel and DELETES %s with all its config and data.%s\n' "$DIM" "$BVMP_DIR" "$RST"
  printf '  %sSystem packages its installer added are not touched.%s\n\n' "$DIM" "$RST"
  ask_yn "Uninstall BVM PANEL now?" || return 2
  ask_yn "Are you sure? Everything of the panel is lost forever." || return 2
  if ask_yn "Also delete its old backups in $STATE_DIR?"; then UNI_BACKUPS=1; else UNI_BACKUPS=0; fi
  printf '\n'
  stage "Stopping panel (services, processes)" app_stop "$BVMP_DIR" || return 1
  stage "Deleting panel files and data" app_remove_dir "$BVMP_DIR" || return 1
  stage "Cleaning leftovers" uni_leftovers bvm-panel || return 1
  return 0
}
module_bvm_panel() {
  CUR_INFO=("BVM PANEL (web panel for the BVM VPS bot)"
            "Source : $BVMP_ZIP_URL"
            "Steps  : download zip, validate, run install.sh"
            "Update : [3] downloads the latest zip and re-applies it"
            "Reinst : [4] fresh copy (old folder is backed up)"
            "Uninst : [6] removes the panel completely"
            "Needs  : root, unzip (auto-installed), internet")
  module_menu bvm-panel "BVM PANEL" install_bvm_panel update_bvm_panel reinstall_bvm_panel "" uninstall_bvm_panel
}

# ============================================================================
#  MODULE 2: MINE PANEL  (everything happens in THIS installer: clone -> install -> admin email + password)
# ============================================================================
PANEL_NODE_FLAGS="--disable-warning=ExperimentalWarning"
PANEL_PORT=3000
panel_installed() { [ -f /etc/systemd/system/minepanel.service ] && [ -d "$PANEL_HOME" ]; }
panel_admin_exists() { [ -f "$PANEL_HOME/data/.admin-created" ]; }

panel_check_os() {
  [ "$PM" = apt ] || { echo "Mine Panel supports Ubuntu / Debian (apt) only."; return 1; }
  echo "apt (Ubuntu / Debian)"
}

panel_fetch_zip() {  # download minepanel.zip -> $PANEL_DIR (HTTPS only; keeps nothing but the files)
  local LOCAL_ZIP=""
  if [ -f "$PANEL_ZIP_URL" ]; then LOCAL_ZIP="$PANEL_ZIP_URL"
  elif [ -f /root/minepanel.zip ] && ! curl -fsS --connect-timeout 5 -o /dev/null -I "$PANEL_ZIP_URL" 2>/dev/null; then LOCAL_ZIP=/root/minepanel.zip; fi
  if [ -z "$LOCAL_ZIP" ]; then
    [[ $PANEL_ZIP_URL == https://* ]] || { echo "Refusing non-HTTPS zip URL: $PANEL_ZIP_URL"; return 1; }
  fi
  command -v unzip >/dev/null 2>&1 || { apt_update; apt-get install -y unzip >>"$LOG_FILE" 2>&1; }
  command -v unzip >/dev/null 2>&1 || { echo "unzip could not be installed (see log)"; return 1; }
  local tmp z src
  tmp=$(mktemp -d) || return 1
  z="$tmp/panel.zip"
  if [ -n "$LOCAL_ZIP" ]; then cp "$LOCAL_ZIP" "$z" || { rm -rf "$tmp"; echo "Cannot read $LOCAL_ZIP"; return 1; }
  else
  curl --proto '=https' --proto-redir '=https' --tlsv1.2 -fsSL --connect-timeout 10 --max-time 180 -o "$z" "$PANEL_ZIP_URL" \
    || { rm -rf "$tmp"; echo "Cannot download $PANEL_ZIP_URL (tip: put minepanel.zip in /root and run again)"; return 1; }
  fi
  unzip -tq "$z" >/dev/null 2>&1 || { rm -rf "$tmp"; echo "Downloaded file is not a valid zip (wrong link?)"; return 1; }
  unzip -q "$z" -d "$tmp/x" || { rm -rf "$tmp"; echo "unzip failed"; return 1; }
  src="$tmp/x"
  # zip may contain one top folder (e.g. minepanel-auth/): use it as the root
  if [ ! -f "$src/server.js" ] && [ "$(find "$src" -mindepth 1 -maxdepth 1 | wc -l)" = 1 ]; then
    src=$(find "$src" -mindepth 1 -maxdepth 1 -type d | head -n1)
  fi
  [ -f "$src/server.js" ] || { rm -rf "$tmp"; echo "server.js not found in the zip"; return 1; }
  rm -rf "$PANEL_DIR"   # staging copy only: the live panel lives in $PANEL_HOME and is untouched here
  mkdir -p "$PANEL_DIR" && cp -a "$src"/. "$PANEL_DIR"/ || { rm -rf "$tmp"; echo "copy failed"; return 1; }
  rm -rf "$tmp"
  echo "zip ok, $(find "$PANEL_DIR" -type f | wc -l) files"
}

panel_check_src() {
  [ -f "$PANEL_DIR/server.js" ] && [ -f "$PANEL_DIR/package.json" ] \
    || { echo "server.js not found in the root of $PANEL_REPO - put the panel files in the zip root"; return 1; }
  echo "panel files found"
}

java_major() {   # major version of a java binary, empty when unknown
  "$1" -version 2>&1 | awk -F'"' '/version/ {split($2,v,"."); print (v[1]=="1"?v[2]:v[1]); exit}'
}

java_install() {   # Paper / Minecraft 26.1+ needs Java 25 or newer
  local cur; cur=$(java_major "$(command -v java 2>/dev/null || echo /nonexistent)")
  if [ -n "$cur" ] && [ "$cur" -ge 25 ] 2>/dev/null; then log "Java $cur already installed"; return 0; fi
  # 1) distro package (Ubuntu 25.10+/Debian with Java 25 available)
  if apt-get install -y openjdk-25-jre-headless >>"$LOG_FILE" 2>&1; then
    cur=$(java_major "$(command -v java)"); [ "${cur:-0}" -ge 25 ] 2>/dev/null && { log "Java 25 installed from apt"; return 0; }
  fi
  # 2) Eclipse Temurin 25 tarball -> /opt/java25 (works on any Linux)
  local arch
  case "$(uname -m)" in
    x86_64|amd64) arch=x64 ;;
    aarch64|arm64) arch=aarch64 ;;
    *) log "unsupported CPU for Java 25: $(uname -m)"; return 1 ;;
  esac
  local tmp; tmp=$(mktemp /tmp/jre25.XXXXXX.tar.gz) || return 1
  curl -fsSL "https://api.adoptium.net/v3/binary/latest/25/ga/linux/$arch/jre/hotspot/normal/eclipse" -o "$tmp" >>"$LOG_FILE" 2>&1 \
    || { rm -f "$tmp"; log "Java 25 download failed"; return 1; }
  rm -rf /opt/java25 && mkdir -p /opt/java25 \
    && tar -xzf "$tmp" -C /opt/java25 --strip-components=1 || { rm -f "$tmp"; log "Java 25 extract failed"; return 1; }
  rm -f "$tmp"
  [ -x /opt/java25/bin/java ] || return 1
  ln -sf /opt/java25/bin/java /usr/local/bin/java   # /usr/local/bin comes before /usr/bin in PATH
  log "Java 25 installed in /opt/java25 (linked as /usr/local/bin/java)"
}

panel_deps() {   # Node.js 22 + Python 3 (Python bots) + Java (Minecraft)
  export DEBIAN_FRONTEND=noninteractive
  apt_update
  apt-get install -y curl ca-certificates gnupg openssl python3 python3-pip python3-venv >>"$LOG_FILE" 2>&1 \
    || { echo "could not install base packages (see log)"; return 1; }
  java_install || log "Java 25 could not be installed automatically"
  local ok=0
  if command -v node >/dev/null 2>&1; then
    node -e 'const [a,b]=process.versions.node.split(".").map(Number);process.exit(a>22||(a===22&&b>=13)?0:1)' && ok=1
  fi
  if [ "$ok" = 0 ]; then
    curl -fsSL https://deb.nodesource.com/setup_22.x 2>>"$LOG_FILE" | bash - >>"$LOG_FILE" 2>&1 || { echo "Node.js repository setup failed (see log)"; return 1; }
    apt-get install -y nodejs >>"$LOG_FILE" 2>&1 || { echo "Node.js install failed (see log)"; return 1; }
  fi
  echo "node $(node -v), $(python3 --version 2>&1 | awk '{print $2}'), java $(java_major "$(command -v java 2>/dev/null || echo /nonexistent)")"
}

panel_files() {  # copy the panel to /opt/minepanel; the live .env and data/ (database, servers, bots) are never touched
  id minepanel >/dev/null 2>&1 || useradd --system --create-home --home-dir "$PANEL_HOME" --shell /usr/sbin/nologin minepanel || return 1
  mkdir -p "$PANEL_HOME" || return 1
  ( cd "$PANEL_DIR" && tar --exclude=.git --exclude=node_modules --exclude=./.env --exclude=./data -cf - . ) \
    | ( cd "$PANEL_HOME" && tar -xf - ) || { echo "copy failed"; return 1; }
  mkdir -p "$PANEL_HOME/data/servers"
  if [ ! -f "$PANEL_HOME/.env" ]; then
    cp "$PANEL_HOME/deploy/env.production.example" "$PANEL_HOME/.env" || return 1
    # Works on any address Cloudflare gives it. BASE_URL is only used for password-reset links.
    sed -i "s|https://panel.example.com|http://localhost:$PANEL_PORT|; s|__GENERATED__|$(openssl rand -hex 32)|" "$PANEL_HOME/.env"
    chmod 600 "$PANEL_HOME/.env"
  fi
  chown -R minepanel:minepanel "$PANEL_HOME"
  echo "installed in $PANEL_HOME"
}

panel_backup() {
  local b="$PANEL_HOME/update-backups/$(date +%Y%m%d-%H%M%S)" f
  mkdir -p "$b" || return 1
  for f in "$PANEL_HOME"/data/minepanel.db "$PANEL_HOME"/data/minepanel.db-wal "$PANEL_HOME"/data/minepanel.db-shm; do [ -f "$f" ] && cp -a "$f" "$b/"; done
  echo "backup: $b"
}

panel_service() {
  cp "$PANEL_HOME/deploy/minepanel.service" /etc/systemd/system/minepanel.service || return 1
  systemctl daemon-reload
  systemctl enable minepanel >/dev/null 2>&1
  systemctl restart minepanel || { echo "systemctl restart failed"; return 1; }
  local i
  for i in $(seq 1 25); do
    curl -fsS "http://127.0.0.1:$PANEL_PORT/healthz" >/dev/null 2>&1 && { echo "panel running on 127.0.0.1:$PANEL_PORT"; return 0; }
    sleep 1
  done
  echo "panel did not start - see: journalctl -u minepanel -n 50 --no-pager"; return 1
}

# Fresh install only: ONE node ("Node 1") with 90% of this VPS's RAM, CPU and disk. Not needed? Admin > Nodes > Delete.
# scripts/create-default-node.js does nothing when a node exists or when it ran before, so a deleted node never comes back.
panel_default_node() {
  local out
  if out=$( cd "$PANEL_HOME" && runuser -u minepanel -- node $PANEL_NODE_FLAGS scripts/create-default-node.js 2>&1 ); then
    printf '%s\n' "$(printf '%s' "$out" | tail -n1)"
  else
    log "default node failed: $out"
    echo "skipped - add a node later in Admin > Nodes"
  fi
  return 0     # never stops the install
}

# Last step: asks for the admin email + password on the terminal and creates the account.
panel_admin() {
  [ -r /dev/tty ] || { echo "no terminal available"; return 1; }
  local email pw pw2 user out try
  printf '  %s%sCreate your admin account%s\n  %s(you will sign in to the panel with this email and password)%s\n\n' "$P" "$BLD" "$RST" "$DIM" "$RST"
  while true; do
    printf '  %sAdmin email (gmail):%s ' "$WHT" "$RST" >/dev/tty;                       IFS= read -r email </dev/tty
    (( ABORT )) && return 130
    email=$(printf '%s' "$email" | tr -d '[:space:]')
    [ -n "$email" ] || { printf '  %sEmail is required.%s\n' "$YEL" "$RST"; continue; }
    [[ $email =~ ^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$ ]] || { printf '  %sThat does not look like a valid email address.%s\n' "$YEL" "$RST"; continue; }
    printf '  %sPassword (10+ characters, letters + numbers):%s ' "$WHT" "$RST" >/dev/tty; IFS= read -rs pw </dev/tty;  printf '\n' >/dev/tty
    printf '  %sPassword again:%s ' "$WHT" "$RST" >/dev/tty;                            IFS= read -rs pw2 </dev/tty; printf '\n' >/dev/tty
    (( ABORT )) && return 130
    [ "$pw" = "$pw2" ] || { printf '  %sThe two passwords do not match. Try again.%s\n\n' "$YEL" "$RST"; continue; }
    if (( ${#pw} < 10 )) || [[ ! $pw =~ [A-Za-z] ]] || [[ ! $pw =~ [0-9] ]]; then
      printf '  %sPassword must be 10+ characters and contain both letters and numbers. Try again.%s\n\n' "$YEL" "$RST"; continue
    fi
    user=$(printf '%s' "${email%%@*}" | tr -c 'A-Za-z0-9_-' '_'); user=${user:0:20}
    [ "${#user}" -ge 3 ] || user="admin"
    for try in 1 2 3; do
      if out=$( cd "$PANEL_HOME" && runuser -u minepanel -- env ADMIN_PASSWORD="$pw" node $PANEL_NODE_FLAGS scripts/create-admin.js "$email" "$user" 2>&1 ); then
        : > "$PANEL_HOME/data/.admin-created"; chown minepanel:minepanel "$PANEL_HOME/data/.admin-created" 2>/dev/null
        printf '  %s%s%s Admin account ready: %s\n' "$GRN" "$OK" "$RST" "$email"
        return 0
      fi
      if printf '%s' "$out" | grep -qi 'taken'; then user="${user:0:15}$((RANDOM % 9000 + 1000))"; continue; fi   # username used: add digits
      break
    done
    printf '  %s%s%s\n\n' "$YEL" "$(printf '%s' "$out" | tail -n1)" "$RST"
  done
}

panel_open_hint() {
  printf '\n  %s%sOpen the panel through Cloudflare%s\n' "$P" "$BLD" "$RST"
  printf '  %sThe panel runs on http://localhost:%s . In your Cloudflare tunnel add a public hostname:%s\n' "$DIM" "$PANEL_PORT" "$RST"
  printf '  %sService HTTP -> localhost:%s  (Zero Trust > Networks > Tunnels). No domain? Free temporary link:%s\n' "$DIM" "$PANEL_PORT" "$RST"
  printf '    %scloudflared tunnel --url http://localhost:%s%s\n' "$WHT" "$PANEL_PORT" "$RST"
  printf '  %sMinecraft players connect to VPS-IP:25565  (ufw allow 25565/tcp)%s\n' "$DIM" "$RST"
  printf '  %sLogs: journalctl -u minepanel -f%s\n' "$DIM" "$RST"
}

# ---- Update: new code from the zip; database, .env, servers and bots (data/) are never touched --------
panel_stop() {
  systemctl stop minepanel >>"$LOG_FILE" 2>&1 || { echo "could not stop the panel service"; return 1; }
  echo "panel stopped (running servers stop with it and come back when it starts)"
}

panel_snapshot() {   # whole data/ + .env + current code -> update-backups/<time>/   (made while the panel is stopped)
  local b="$PANEL_HOME/update-backups/$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$b" "$STATE_DIR" || return 1
  ( cd "$PANEL_HOME" && tar --exclude=./update-backups --exclude=./data/servers -cf "$b/state.tar" . ) \
    || { echo "backup failed - nothing was changed"; return 1; }
  chmod 600 "$b/state.tar"
  PANEL_LAST_BACKUP="$b"; printf '%s\n' "$b" >"$STATE_DIR/panel-last-backup" 2>/dev/null
  # keep only the 5 newest backups
  ls -1dt "$PANEL_HOME"/update-backups/*/ 2>/dev/null | tail -n +6 | xargs -r rm -rf
  echo "backup: $b"
}

panel_stop_backup() { panel_stop && panel_snapshot; }

panel_update_files() {  # replace code only; .env and data/ stay exactly as they are
  local d
  for d in src public scripts deploy tests; do rm -rf "${PANEL_HOME:?}/$d"; done
  ( cd "$PANEL_DIR" && tar --exclude=.git --exclude=node_modules --exclude=./.env --exclude=./data -cf - . ) \
    | ( cd "$PANEL_HOME" && tar -xf - ) || { echo "copy failed"; return 1; }
  chown -R minepanel:minepanel "$PANEL_HOME" 2>/dev/null
  echo "new code in place; data and .env kept"
}

panel_rollback() {  # put the code from the pre-update backup back (data/ was never changed, so it is left as is)
  local b; b=$(cat "$STATE_DIR/panel-last-backup" 2>/dev/null)
  [ -f "$b/state.tar" ] || return 1
  local d; for d in src public scripts deploy tests; do rm -rf "${PANEL_HOME:?}/$d"; done
  ( cd "$PANEL_HOME" && tar -xf "$b/state.tar" --exclude=./.env --exclude=./data ) || return 1
  chown -R minepanel:minepanel "$PANEL_HOME" 2>/dev/null
  systemctl restart minepanel >>"$LOG_FILE" 2>&1
}

update_mine_panel() {
  STAGE_TOTAL=6; STAGE_DONE=0
  if ! panel_installed; then
    printf '  %s%s%s Mine Panel is not installed yet. Use [1] Start Install first.\n' "$YEL" "$WRN" "$RST"; return 1
  fi
  printf '  %sYour database, users, servers, bots, files and .env are kept.%s\n' "$DIM" "$RST"
  printf '  %sThe panel restarts for a few seconds (running servers restart with it).%s\n\n' "$DIM" "$RST"
  ask_yn "Update Mine Panel now?" || return 2
  rm -f "$STATE_DIR/panel-last-backup"
  ROLLBACK_FN=rb_panel_update
  ABORT_MSG="Update cancelled - the previous version was restored and started. Your data was kept."
  printf '\n'
  stage "Preflight: disk & network" preflight "$PANEL_ZIP_URL" || return 1
  stage "Downloading new version (zip)" panel_fetch_zip || return 1          # live panel is still untouched here
  stage "Installing Node.js, Python, Java (if missing)" panel_deps || return 1
  stage "Stopping panel + backup (database, .env)" panel_stop_backup || { systemctl start minepanel >/dev/null 2>&1; return 1; }
  stage "Installing new code" panel_update_files || { panel_rollback; return 1; }
  if ! stage "Starting panel service" panel_service; then
    printf '  %s%s%s New version did not start - restoring the previous code...\n' "$YEL" "$WRN" "$RST"
    panel_rollback && printf '  %s%s%s Previous version restored. Your data was never changed.\n' "$GRN" "$OK" "$RST"
    return 1
  fi
  mark_installed mine-panel
  panel_open_hint
  return 0
}

install_mine_panel() {
  local update=0
  panel_installed && update=1
  STAGE_TOTAL=7; STAGE_DONE=0
  if (( update )); then
    printf '  %s%s%s Mine Panel is already installed - this will UPDATE it.\n' "$YEL" "$WRN" "$RST"
    ask_yn "Update now? Your data, servers and admin login are kept." || return 2
    ABORT_MSG="Update cancelled - run Install again to finish it. Your data was kept."
  else
    RB_HOME_PRE=0; [ -e "$PANEL_HOME" ] && RB_HOME_PRE=1
    RB_USER_PRE=0; id minepanel >/dev/null 2>&1 && RB_USER_PRE=1
    ROLLBACK_FN=rb_mine_panel_fresh      # Ctrl+C removes the half-done install again
  fi
  printf '\n'
  stage "Preflight: disk & network" preflight "$PANEL_ZIP_URL" || return 1
  stage "Checking system (Ubuntu / Debian)" panel_check_os || return 1
  stage "Downloading Mine Panel (zip)" panel_fetch_zip || return 1
  stage "Checking panel files" panel_check_src || return 1
  stage "Installing Node.js, Python, Java" panel_deps || return 1
  if (( update )); then
    STAGE_TOTAL=$(( STAGE_TOTAL + 1 ))
    stage "Backing up database" panel_backup || return 1
  fi
  stage "Installing panel files" panel_files || return 1
  stage "Starting panel service" panel_service || return 1
  if (( ! update )); then
    STAGE_TOTAL=$(( STAGE_TOTAL + 1 ))
    stage "Creating node (90% of this VPS)" panel_default_node
  fi
  if panel_admin_exists; then
    printf '  %s%s%s %-34s %skept (already exists)%s\n' "$GRN" "$OK" "$RST" "Admin account" "$DIM" "$RST"
  else
    STAGE_TOTAL=$(( STAGE_TOTAL + 1 ))
    stage_fg "Admin account (email + password)" panel_admin || return 1
  fi
  mark_installed mine-panel
  panel_open_hint
  return 0
}

# ---- Reinstall: fresh code + service. Optionally wipes ALL data (database, users, servers, bots) ------------
panel_reinstall_remove() {   # stop + remove service and old code (data/.env are kept unless PANEL_WIPE=1)
  systemctl stop minepanel >>"$LOG_FILE" 2>&1 || true
  systemctl disable minepanel >>"$LOG_FILE" 2>&1 || true
  rm -f /etc/systemd/system/minepanel.service
  systemctl daemon-reload >>"$LOG_FILE" 2>&1 || true
  if (( PANEL_WIPE )); then
    rm -rf "${PANEL_HOME:?}" || return 1
    rm -f "$STATE_DIR/mine-panel.installed"
    echo "panel and ALL data removed"
  else
    panel_snapshot || return 1
    local d; for d in src public scripts deploy tests; do rm -rf "${PANEL_HOME:?}/$d"; done
    echo "old code removed; data and .env kept"
  fi
}

reinstall_mine_panel() {
  STAGE_TOTAL=7; STAGE_DONE=0; PANEL_WIPE=0
  if ! panel_installed; then
    printf '  %s%s%s Mine Panel is not installed yet. Use [1] Start Install first.\n' "$YEL" "$WRN" "$RST"; return 1
  fi
  printf '  %sThe panel is removed and installed again from the latest zip.%s\n' "$DIM" "$RST"
  printf '  %sBy default your database, users, servers, bots and .env are kept.%s\n\n' "$DIM" "$RST"
  ask_yn "Reinstall Mine Panel now?" || return 2
  printf '\n  %sOptional: a COMPLETELY clean install (deletes users, servers, bots, database).%s' "$RED" "$RST"
  if ask_yn "Delete ALL panel data too?"; then
    ask_yn "Are you sure? This cannot be undone." || return 2
    PANEL_WIPE=1
  fi
  printf '\n'
  stage "Preflight: disk & network" preflight "$PANEL_ZIP_URL" || return 1
  stage "Downloading Mine Panel (zip)" panel_fetch_zip || return 1        # live panel is untouched until here
  stage "Checking panel files" panel_check_src || return 1
  stage "Installing Node.js, Python, Java" panel_deps || return 1
  rm -f "$STATE_DIR/panel-last-backup"
  ROLLBACK_FN=rb_panel_reinstall
  ABORT_MSG="Reinstall cancelled - the previous panel was restored."
  stage "Removing old panel" panel_reinstall_remove || return 1
  stage "Installing panel files" panel_files || return 1
  stage "Starting panel service" panel_service || return 1
  if (( PANEL_WIPE )); then      # clean install: the node is created again; without a wipe the admin's nodes are kept as they are
    STAGE_TOTAL=$(( STAGE_TOTAL + 1 ))
    stage "Creating node (90% of this VPS)" panel_default_node
  fi
  if panel_admin_exists; then
    printf '  %s%s%s %-34s %skept (already exists)%s\n' "$GRN" "$OK" "$RST" "Admin account" "$DIM" "$RST"
  else
    STAGE_TOTAL=$(( STAGE_TOTAL + 1 ))
    stage_fg "Admin account (email + password)" panel_admin || return 1
  fi
  mark_installed mine-panel
  panel_open_hint
  return 0
}

# ---- Users: create / delete / view ---------------------------------------------------------------------------
mp_users_prepare() {   # writes the helper next to the database (data/ is never replaced by updates)
  panel_installed || { printf '  %s%s%s Mine Panel is not installed yet. Install it first.\n' "$YEL" "$WRN" "$RST"; return 1; }
  [ -f "$PANEL_HOME/data/minepanel.db" ] || { printf '  %s%s%s Panel database not found yet - start the panel once, then try again.\n' "$YEL" "$WRN" "$RST"; return 1; }
  cat >"$PANEL_HOME/data/.mfx-users.js" <<'MFXJS'
// MineFlareX user helper - list / setrole / delete / copypass (schema is auto-detected)
const { DatabaseSync } = require('node:sqlite');
const [cmd, a1, a2] = process.argv.slice(2);
const db = new DatabaseSync(process.env.MFX_DB);
db.exec('PRAGMA busy_timeout = 5000');
db.exec('PRAGMA foreign_keys = ON');
const die = (m, c = 1) => { console.error(m); process.exit(c); };
const tables = db.prepare("SELECT name FROM sqlite_master WHERE type='table'").all().map(r => r.name);
const ut = ['users', 'user', 'accounts'].find(t => tables.includes(t));
if (!ut) die('users table not found (tables: ' + tables.join(', ') + ')', 3);
const colsOf = t => db.prepare(`PRAGMA table_info("${t}")`).all().map(c => c.name);
const cols = colsOf(ut);
const pick = (...n) => n.find(x => cols.includes(x));
const cId = pick('id', 'user_id'), cEmail = pick('email', 'mail'), cUser = pick('username', 'name', 'user_name'),
      cRole = pick('role', 'user_role', 'type'), cAdm = pick('is_admin', 'admin', 'isAdmin');
if (!cId || !cEmail) die('could not find id/email columns in table ' + ut + ' (columns: ' + cols.join(', ') + ')', 3);
const isAdmin = r => cRole ? /admin/i.test(String(r[cRole] ?? '')) : cAdm ? !!r[cAdm] : false;
const roleOf = r => cRole || cAdm ? (isAdmin(r) ? 'admin' : 'user') : '-';
const all = () => db.prepare(`SELECT * FROM "${ut}" ORDER BY "${cId}"`).all();
const find = e => db.prepare(`SELECT * FROM "${ut}" WHERE lower("${cEmail}") = lower(?)`).get(e || '');

if (cmd === 'list') {
  for (const r of all()) console.log([r[cId], cUser ? r[cUser] : '-', r[cEmail], roleOf(r)].join('\t'));
} else if (cmd === 'setrole') {
  const r = find(a1); if (!r) die('No user with that email', 4);
  const admin = a2 === 'admin';
  if (cRole) {
    let val = 'admin';
    if (!admin) {
      const seen = db.prepare(`SELECT DISTINCT "${cRole}" v FROM "${ut}"`).all().map(x => String(x.v)).filter(v => !/admin/i.test(v));
      val = seen.includes('user') ? 'user' : (seen[0] || 'user');
    }
    db.prepare(`UPDATE "${ut}" SET "${cRole}" = ? WHERE "${cId}" = ?`).run(val, r[cId]);
  } else if (cAdm) {
    db.prepare(`UPDATE "${ut}" SET "${cAdm}" = ? WHERE "${cId}" = ?`).run(admin ? 1 : 0, r[cId]);
  } else die('no role/admin column found - cannot change the role', 6);
  console.log('role set to ' + a2);
} else if (cmd === 'delete') {
  const r = find(a1); if (!r) die('No user with that email', 4);
  if (isAdmin(r) && all().filter(isAdmin).length <= 1) die('Cannot delete the last admin account', 5);
  const id = r[cId];
  for (const t of tables) {                       // login sessions / tokens of this user
    if (t === ut || !/session|token|reset|remember|login/i.test(t)) continue;
    const c = colsOf(t).find(x => /^(user_?id|userid|user)$/i.test(x));
    if (c) { try { db.prepare(`DELETE FROM "${t}" WHERE "${c}" = ?`).run(id); } catch (e) {} }
  }
  try { db.prepare(`DELETE FROM "${ut}" WHERE "${cId}" = ?`).run(id); }
  catch (e) { die('Could not delete: this user still owns data (servers/bots). Delete those in the panel first. (' + e.message + ')', 7); }
  console.log('deleted ' + a1);
} else if (cmd === 'copypass') {                 // copy the password hash of temp user a1 onto user a2, then remove temp user a1
  const src = find(a1), dst = find(a2);
  if (!src) die('Temporary user not found', 4);
  if (!dst) die('No user with that email', 4);
  const pc = cols.filter(c => /pass|hash|salt/i.test(c) && ![cId, cEmail, cUser].includes(c) && !/(reset|token|expir|_at$|must|force|require)/i.test(c));
  if (!pc.length) die('password column not found in table ' + ut + ' (columns: ' + cols.join(', ') + ')', 6);
  db.prepare(`UPDATE "${ut}" SET ${pc.map(c => `"${c}" = ?`).join(', ')} WHERE "${cId}" = ?`).run(...pc.map(c => src[c]), dst[cId]);
  const clean = id => {                            // login sessions / tokens: old password must stop working everywhere
    for (const t of tables) {
      if (t === ut || !/session|token|reset|remember|login/i.test(t)) continue;
      const c = colsOf(t).find(x => /^(user_?id|userid|user)$/i.test(x));
      if (c) { try { db.prepare(`DELETE FROM "${t}" WHERE "${c}" = ?`).run(id); } catch (e) {} }
    }
  };
  clean(dst[cId]); clean(src[cId]);
  const done = [];
  for (const c of cols) {                          // lockout counters / lock times on the user row (15-min login limit)
    if (!/(fail|attempt|lock|block|throttl)/i.test(c) || [cId, cEmail, cUser, cRole].includes(c)) continue;
    const isTime = /(_at$|until|expir|time|date)/i.test(c);
    for (const v of (isTime ? [null, 0] : [0, null])) {
      try { db.prepare(`UPDATE "${ut}" SET "${c}" = ? WHERE "${cId}" = ?`).run(v, dst[cId]); done.push(c); break; } catch (e) {}
    }
  }
  for (const t of tables) {                        // separate login-attempt / rate-limit tables
    if (t === ut || !/(attempt|throttl|rate.?limit|lockout|login_fail|failed)/i.test(t)) continue;
    for (const c of colsOf(t)) {
      if (!/^(user_?id|userid|user|email|identifier|username|key|account)$/i.test(c)) continue;
      const em = String(dst[cEmail]).toLowerCase();
      for (const [w, a] of [[`"${c}" = ?`, dst[cId]], [`lower(CAST("${c}" AS TEXT)) = ?`, em], [`lower(CAST("${c}" AS TEXT)) LIKE ?`, '%' + em + '%']]) {
        try { db.prepare(`DELETE FROM "${t}" WHERE ${w}`).run(a); done.push(t); } catch (e) {}
      }
    }
  }
  try { db.prepare(`DELETE FROM "${ut}" WHERE "${cId}" = ?`).run(src[cId]); }
  catch (e) { die('Password changed, but the temporary helper user could not be removed (' + a1 + '): ' + e.message, 7); }
  console.log('password updated for ' + a2 + (done.length ? ' | login limit cleared: ' + [...new Set(done)].join(', ') : ''));
} else die('unknown command', 2);
MFXJS
  chown minepanel:minepanel "$PANEL_HOME/data/.mfx-users.js" 2>/dev/null
  chmod 600 "$PANEL_HOME/data/.mfx-users.js"
}
mp_users_run() { ( cd "$PANEL_HOME" && runuser -u minepanel -- env MFX_DB="$PANEL_HOME/data/minepanel.db" node $PANEL_NODE_FLAGS "$PANEL_HOME/data/.mfx-users.js" "$@" 2>&1 ); }

mp_users_show() {   # prints the user table
  local out line id un em ro n=0
  out=$(mp_users_run list) || { printf '  %s%s%s\n' "$RED" "$(printf '%s' "$out" | tail -n1)" "$RST"; return 1; }
  printf '  %s%-5s %-18s %-32s %s%s\n' "$P$BLD" "ID" "USERNAME" "EMAIL" "ROLE" "$RST"
  while IFS=$'\t' read -r id un em ro; do
    [ -n "$id" ] || continue
    n=$((n + 1))
    printf '  %-5s %-18s %-32s %s\n' "${id:0:5}" "${un:0:18}" "${em:0:32}" "$ro"
  done <<<"$out"
  (( n )) || printf '  %sNo users yet.%s\n' "$DIM" "$RST"
  printf '\n  %sTotal: %d%s\n' "$DIM" "$n" "$RST"
}

mp_user_view() { mp_users_prepare || return 1; mp_users_show; }

mp_user_create() {
  mp_users_prepare || return 1
  [ -r /dev/tty ] || { echo "no terminal available"; return 1; }
  local admin=0 email pw user out try role=user
  printf '  %s%sCreate a new user%s\n\n' "$P" "$BLD" "$RST"
  ask_yn "Should this user be an ADMIN?" && { admin=1; role=admin; }
  printf '\n'
  while true; do
    printf '  %sEmail (gmail):%s ' "$WHT" "$RST" >/dev/tty; IFS= read -r email </dev/tty
    (( ABORT )) && return 130
    email=$(printf '%s' "$email" | tr -d '[:space:]')
    [ -n "$email" ] || { printf '  %sEmail is required.%s\n' "$YEL" "$RST"; continue; }
    [[ $email =~ ^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$ ]] || { printf '  %sThat does not look like a valid email address.%s\n' "$YEL" "$RST"; continue; }
    if mp_users_run list | cut -f3 | grep -qix -- "$email"; then printf '  %sThis email already has an account.%s\n' "$YEL" "$RST"; continue; fi
    printf '  %sPassword (10+ characters, letters + numbers):%s ' "$WHT" "$RST" >/dev/tty; IFS= read -rs pw </dev/tty; printf '\n' >/dev/tty
    (( ABORT )) && return 130
    if (( ${#pw} < 10 )) || [[ ! $pw =~ [A-Za-z] ]] || [[ ! $pw =~ [0-9] ]]; then
      printf '  %sPassword must be 10+ characters and contain both letters and numbers. Try again.%s\n\n' "$YEL" "$RST"; continue
    fi
    user=$(printf '%s' "${email%%@*}" | tr -c 'A-Za-z0-9_-' '_'); user=${user:0:20}
    [ "${#user}" -ge 3 ] || user="user${RANDOM}"
    for try in 1 2 3; do
      (( admin )) || { RB_TMAIL=$email; ROLLBACK_FN=rb_tmp_user; }    # created as admin first: Ctrl+C must not leave it as one
      if out=$( cd "$PANEL_HOME" && runuser -u minepanel -- env ADMIN_PASSWORD="$pw" node $PANEL_NODE_FLAGS scripts/create-admin.js "$email" "$user" 2>&1 ); then
        if (( ! admin )); then
          if ! out=$(mp_users_run setrole "$email" user); then
            mp_users_run delete "$email" >/dev/null 2>&1   # never leave an unwanted admin behind
            printf '  %s%s%s\n  %sCould not make the account a normal user, so it was removed.%s\n' "$RED" "$(printf '%s' "$out" | tail -n1)" "$RST" "$RED" "$RST"
            return 1
          fi
        fi
        ROLLBACK_FN=""
        printf '  %s%s%s User created: %s  (%s)\n' "$GRN" "$OK" "$RST" "$email" "$role"
        return 0
      fi
      if printf '%s' "$out" | grep -qi 'taken'; then user="${user:0:15}$((RANDOM % 9000 + 1000))"; continue; fi
      break
    done
    printf '  %s%s%s\n\n' "$YEL" "$(printf '%s' "$out" | tail -n1)" "$RST"
    return 1
  done
}

mp_user_delete() {
  mp_users_prepare || return 1
  [ -r /dev/tty ] || { echo "no terminal available"; return 1; }
  local email out
  mp_users_show || return 1
  printf '\n  %sEmail of the user to delete (empty = cancel):%s ' "$WHT" "$RST" >/dev/tty; IFS= read -r email </dev/tty
    (( ABORT )) && return 130
  email=$(printf '%s' "$email" | tr -d '[:space:]')
  [ -n "$email" ] || { printf '  %s%s Cancelled - nothing was changed.%s\n' "$YEL" "$WRN" "$RST"; return 2; }
  mp_users_run list | cut -f3 | grep -qix -- "$email" || { printf '  %s%s%s No user with that email.\n' "$YEL" "$WRN" "$RST"; return 1; }
  ask_yn "Delete $email permanently?" || { printf '  %s%s Cancelled - nothing was changed.%s\n' "$YEL" "$WRN" "$RST"; return 2; }
  if out=$(mp_users_run delete "$email"); then
    printf '  %s%s%s User deleted: %s\n' "$GRN" "$OK" "$RST" "$email"; return 0
  fi
  printf '  %s%s%s\n' "$RED" "$(printf '%s' "$out" | tail -n1)" "$RST"; return 1
}

mp_user_resetpw() {
  mp_users_prepare || return 1
  [ -r /dev/tty ] || { echo "no terminal available"; return 1; }
  local email pw pw2 tuser tmail out id un em ro n=0 sel
  local -a EM=() RO=()
  out=$(mp_users_run list) || { printf '  %s%s%s\n' "$RED" "$(printf '%s' "$out" | tail -n1)" "$RST"; return 1; }
  printf '  %sSelect the user:%s\n\n' "$P$BLD" "$RST"
  while IFS=$'\t' read -r id un em ro; do
    [ -n "$em" ] || continue
    n=$((n + 1)); EM[$n]=$em; RO[$n]=$ro
    printf '  %s%2d%s  %s  %s(%s)%s\n' "$WHT$BLD" "$n" "$RST" "$em" "$DIM" "$ro" "$RST"
  done <<<"$out"
  (( n )) || { printf '  %sNo users yet.%s\n' "$DIM" "$RST"; return 1; }
  while true; do
    printf '\n  %sEnter number 1-%d (empty = cancel):%s ' "$WHT" "$n" "$RST" >/dev/tty; IFS= read -r sel </dev/tty
    sel=$(printf '%s' "$sel" | tr -d '[:space:]')
    [ -n "$sel" ] || { printf '  %s%s Cancelled - nothing was changed.%s\n' "$YEL" "$WRN" "$RST"; return 2; }
    [[ $sel =~ ^[0-9]+$ ]] && (( sel >= 1 && sel <= n )) && break
    printf '  %sInvalid number.%s\n' "$YEL" "$RST"
  done
  email=${EM[$sel]}
  printf '\n  %sSelected: %s%s\n\n' "$DIM" "$email" "$RST"
  while true; do
    printf '  %sNew password (10+ characters, letters + numbers, empty = cancel):%s ' "$WHT" "$RST" >/dev/tty; IFS= read -rs pw </dev/tty; printf '\n' >/dev/tty
    [ -n "$pw" ] || { printf '  %s%s Cancelled - nothing was changed.%s\n' "$YEL" "$WRN" "$RST"; return 2; }
    if (( ${#pw} < 10 )) || [[ ! $pw =~ [A-Za-z] ]] || [[ ! $pw =~ [0-9] ]]; then
      printf '  %sPassword must be 10+ characters and contain both letters and numbers. Try again.%s\n\n' "$YEL" "$RST"; continue
    fi
    printf '  %sConfirm new password:%s ' "$WHT" "$RST" >/dev/tty; IFS= read -rs pw2 </dev/tty; printf '\n' >/dev/tty
    [ "$pw" = "$pw2" ] || { printf '  %sThe two passwords do not match. Try again.%s\n\n' "$YEL" "$RST"; continue; }
    break
  done
  ask_yn "Reset password for $email? (y/n)" || { printf '  %s%s Cancelled - nothing was changed.%s\n' "$YEL" "$WRN" "$RST"; return 2; }
  # The panel's own create-admin.js hashes the password (so the hash format always matches the panel);
  # that hash is copied to the real user and the temporary helper user is removed again.
  tuser="mfxr${RANDOM}${RANDOM}"; tmail="${tuser}@example.com"
  RB_TMAIL=$tmail; ROLLBACK_FN=rb_tmp_user      # the temporary helper user must never stay behind after Ctrl+C
  if ! out=$( cd "$PANEL_HOME" && runuser -u minepanel -- env ADMIN_PASSWORD="$pw" node $PANEL_NODE_FLAGS scripts/create-admin.js "$tmail" "$tuser" 2>&1 ); then
    printf '  %s%s%s\n' "$RED" "$(printf '%s' "$out" | tail -n1)" "$RST"; return 1
  fi
  if out=$(mp_users_run copypass "$tmail" "$email"); then
    printf '  %s%s%s Password reset for: %s\n' "$GRN" "$OK" "$RST" "$email"
    printf '  %s%s%s\n' "$DIM" "$(printf '%s' "$out" | tail -n1)" "$RST"
    printf '  %sThe user was logged out everywhere and the 15-minute login limit was cleared.%s\n' "$DIM" "$RST"
    if systemctl is-active --quiet minepanel 2>/dev/null; then
      printf '\n  %sIf the panel still shows "too many attempts", the limit lives in the panel memory.%s\n' "$DIM" "$RST"
      if ask_yn "Restart the panel now to clear it? (data is kept; running servers may stop briefly)"; then
        systemctl restart minepanel && printf '  %s%s%s Panel restarted.\n' "$GRN" "$OK" "$RST" \
          || printf '  %s%s%s Could not restart the panel.\n' "$YEL" "$WRN" "$RST"
      fi
    fi
    return 0
  fi
  mp_users_run delete "$tmail" >/dev/null 2>&1   # never leave the temporary user behind
  printf '  %s%s%s\n' "$RED" "$(printf '%s' "$out" | tail -n1)" "$RST"; return 1
}

run_user_action() {  # title fn
  REDRAW=""
  header_small "$1"
  box_bot
  printf '\n'
  op_call "$2"
  press_any_key
}

draw_users_menu() {
  header_small "MINE PANEL - USERS"
  box_row "Panel : $(panel_installed && echo installed || echo 'not installed')" "$DIM"
  box_sep
  box_kv "[1]" "Create" "New user (admin yes/no, gmail, password)"
  box_kv "[2]" "Delete" "Delete a user by email"
  box_kv "[3]" "View"   "List all users"
  box_kv "[4]" "Reset Password" "Set a new password for a user"
  box_kv "[0]" "Back"   "Back to Mine Panel menu"
  box_bot
  [ -n "$MSG" ] && printf '\n%*s%s%s%s\n' "$PAD" '' "$RED" "$MSG" "$RST"
  printf '\n%*s%sSelect option:%s ' "$PAD" '' "$P$BLD" "$RST"
}

module_panel_users() {
  MSG=""; local first=1
  while true; do
    REDRAW=draw_users_menu
    if (( first )); then draw_anim draw_users_menu; first=0; else draw_users_menu; fi
    read_key || exit 0
    MSG=""
    case $KEY in
      1) run_user_action "USERS - CREATE" mp_user_create ;;
      2) run_user_action "USERS - DELETE" mp_user_delete ;;
      3) run_user_action "USERS - VIEW"   mp_user_view ;;
      4) run_user_action "USERS - RESET PASSWORD" mp_user_resetpw ;;
      0|b|B) return 0 ;;
      q|Q) do_exit ;;
      $'\e') drain_esc; MSG="Invalid input. Use 1, 2, 3, 4 or 0." ;;
      "") MSG="Please press 1, 2, 3, 4 or 0." ;;
      *) MSG="Invalid option '${KEY//[^[:print:]]/?}'. Use 1, 2, 3, 4 or 0." ;;
    esac
  done
}

# ---- Uninstall: removes the panel, ALL its data and its system user ----------------------------------------
mp_remove_service() {
  systemctl stop minepanel >>"$LOG_FILE" 2>&1 || true
  systemctl disable minepanel >>"$LOG_FILE" 2>&1 || true
  rm -f /etc/systemd/system/minepanel.service
  systemctl daemon-reload >>"$LOG_FILE" 2>&1 || true
  if id minepanel >/dev/null 2>&1; then          # servers and bots run as this user
    pkill -TERM -u minepanel >/dev/null 2>&1 && sleep 2
    pkill -KILL -u minepanel >/dev/null 2>&1
  fi
  echo "service and all panel processes stopped"
  return 0
}
mp_remove_files() { app_remove_dir "$PANEL_HOME" && app_remove_dir "$PANEL_DIR"; }
mp_remove_user() {
  id minepanel >/dev/null 2>&1 || { echo "no system user to remove"; return 0; }
  userdel -f minepanel >>"$LOG_FILE" 2>&1 || userdel minepanel >>"$LOG_FILE" 2>&1 || { echo "could not remove user minepanel (see log)"; return 1; }
  echo "user minepanel removed"
}

rb_mine_panel_fresh() {   # Ctrl+C during a first install: remove what this run created
  mp_remove_service
  rm -rf "${PANEL_DIR:?}"
  if (( ! RB_HOME_PRE )); then
    app_remove_dir "$PANEL_HOME"
    (( RB_USER_PRE )) || mp_remove_user
  fi
  rm -f "$STATE_DIR/mine-panel.installed"
  rmdir "$INSTALL_ROOT" 2>/dev/null
  echo "half-done install removed"
  return 0
}

rb_panel_update() {   # Ctrl+C during an update: old code back (if it was being replaced), panel running again
  local b; b=$(cat "$STATE_DIR/panel-last-backup" 2>/dev/null)
  if [ -n "$b" ] && [ -f "$b/state.tar" ]; then
    panel_rollback && echo "previous version restored and started"
  else
    systemctl start minepanel >>"$LOG_FILE" 2>&1
    echo "panel started again, nothing was replaced"
  fi
  return 0
}

rb_panel_reinstall() {   # Ctrl+C during a reinstall: bring the old panel (code + service) back
  local b d; b=$(cat "$STATE_DIR/panel-last-backup" 2>/dev/null)
  if (( PANEL_WIPE )) && [ ! -f "$PANEL_HOME/data/.admin-created" ]; then
    rb_mine_panel_fresh      # data is already wiped and the new install is incomplete: nothing to go back to
    echo "wiped install cancelled - Mine Panel removed, run Install again"
    return 0
  fi
  if [ -n "$b" ] && [ -f "$b/state.tar" ]; then
    for d in src public scripts deploy tests; do rm -rf "${PANEL_HOME:?}/$d"; done
    ( cd "$PANEL_HOME" && tar -xf "$b/state.tar" --exclude=./.env --exclude=./data )
    chown -R minepanel:minepanel "$PANEL_HOME" 2>/dev/null
  fi
  if [ -f "$PANEL_HOME/deploy/minepanel.service" ]; then
    cp "$PANEL_HOME/deploy/minepanel.service" /etc/systemd/system/minepanel.service
    systemctl daemon-reload >>"$LOG_FILE" 2>&1
    systemctl enable minepanel >>"$LOG_FILE" 2>&1
    systemctl restart minepanel >>"$LOG_FILE" 2>&1
  fi
  echo "previous panel restored"
  return 0
}

uninstall_mine_panel() {
  STAGE_TOTAL=4; STAGE_DONE=0
  ABORT_MSG="Uninstall was interrupted - run Uninstall again to finish."
  if [ ! -e "$PANEL_HOME" ] && [ ! -f /etc/systemd/system/minepanel.service ] && ! id minepanel >/dev/null 2>&1; then
    printf '  %s%s%s Mine Panel is not installed - nothing to remove.\n' "$YEL" "$WRN" "$RST"; return 1
  fi
  printf '  %sThis stops the panel and DELETES %s:%s\n' "$RED" "$PANEL_HOME" "$RST"
  printf '  %sdatabase, users, Minecraft servers + worlds, bots, files and update backups.%s\n' "$RED" "$RST"
  printf '  %sNode.js, Python and Java stay installed (other programs may use them).%s\n\n' "$DIM" "$RST"
  ask_yn "Uninstall Mine Panel now?" || return 2
  ask_yn "Are you absolutely sure? ALL panel data is lost forever." || return 2
  printf '\n'
  stage "Stopping panel + its processes" mp_remove_service || return 1
  stage "Deleting panel files and data" mp_remove_files || return 1
  stage "Removing system user" mp_remove_user || return 1
  stage "Cleaning leftovers" uni_leftovers mine-panel || return 1
  return 0
}

# ---- Panel Control: start / stop / restart the minepanel service --------------------------------------------
draw_panel_ctl_menu() {
  header_small "PANEL CONTROL"
  if systemctl is-active --quiet minepanel 2>/dev/null; then box_info "Status" "running"; else box_info "Status" "stopped"; fi
  box_sep
  box_kv "[1]" "Start"   "Start the panel"
  box_kv "[2]" "Stop"    "Stop the panel"
  box_kv "[3]" "Restart" "Restart the panel"
  box_kv "[B]" "Back"    "Back to Mine Panel menu"
  box_bot
  [ -n "$MSG" ] && printf '\n%*s%s%s%s\n' "$PAD" '' "$YEL" "$MSG" "$RST"
  printf '\n%*s%sEnter choice [1-3, B=Back]:%s ' "$PAD" '' "$P$BLD" "$RST"
}

panel_ctl() {   # start|stop|restart
  if [ "$(id -u)" != 0 ]; then MSG="Run the installer as root (sudo)."; return 1; fi
  if ! panel_installed; then MSG="Mine Panel is not installed. Use [1] Start Install first."; return 1; fi
  if ! systemctl "$1" minepanel >>"$LOG_FILE" 2>&1; then MSG="Could not $1 the panel. See: journalctl -u minepanel -n 50"; return 1; fi
  if [ "$1" = stop ]; then MSG="Panel stopped."; return 0; fi
  sleep 2
  if systemctl is-active --quiet minepanel; then MSG="Panel is running."
  else MSG="Panel did not stay running. See: journalctl -u minepanel -n 50"; return 1; fi
}

module_panel_control() {
  MSG=""
  while true; do
    REDRAW=draw_panel_ctl_menu
    draw_panel_ctl_menu
    read_key || exit 0
    MSG=""
    case $KEY in
      1) panel_ctl start ;;
      2) panel_ctl stop ;;
      3) panel_ctl restart ;;
      b|B|0) MSG=""; return 0 ;;
      *) MSG="Please press 1, 2, 3 or B." ;;
    esac
  done
}

module_mine_panel() {
  CUR_INFO=("Mine Panel (Minecraft + Bot hosting)"
            "Source : $PANEL_ZIP_URL"
            "Steps  : download zip, install Node/Python/Java, start panel"
            "Last   : asks the admin email + password"
            "Update : menu [3] keeps all your data"
            "Reinst : [4] fresh install (data kept unless you choose to wipe)"
            "Users  : [5] create / delete / view / reset password"
            "Uninst : [6] removes panel, data and system user"
            "Control: [7] start / stop / restart")
  module_menu mine-panel "MINE PANEL" install_mine_panel update_mine_panel reinstall_mine_panel module_panel_users uninstall_mine_panel module_panel_control
}

# ============================================================================
#  MODULE 3: CLOUDFLARE TUNNEL  (install cloudflared + connect with token / uninstall)
# ============================================================================
CF_TOKEN=""
cf_installed()      { command -v cloudflared >/dev/null 2>&1; }
cf_service_exists() { [ -f /etc/systemd/system/cloudflared.service ]; }

cf_status() {
  if cf_service_exists; then
    if systemctl is-active --quiet cloudflared 2>/dev/null; then echo "installed - tunnel running"
    else echo "installed - tunnel NOT running"; fi
  elif cf_installed; then
    if pgrep -x cloudflared >/dev/null 2>&1; then echo "cloudflared installed - tunnel running (no systemd)"
    else echo "cloudflared installed - no tunnel connected"; fi
  else echo "not installed"; fi
}

cf_arch() {
  case "$(uname -m)" in
    x86_64|amd64) echo amd64 ;;
    aarch64|arm64) echo arm64 ;;
    armv7l|armv8l|armhf) echo arm ;;
    armv6l) echo arm ;;
    i386|i686) echo 386 ;;
    *) echo "" ;;
  esac
}

# Fallback: download the official binary straight from GitHub releases (no apt key needed)
cf_install_bin() {
  local arch url
  arch=$(cf_arch); [ -n "$arch" ] || { echo "unsupported CPU: $(uname -m)"; return 1; }
  url="https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-$arch"
  curl --proto '=https' --tlsv1.2 -fsSL --retry 3 --connect-timeout 15 "$url" -o /usr/local/bin/cloudflared.new \
    || { rm -f /usr/local/bin/cloudflared.new; echo "cannot download cloudflared binary"; return 1; }
  chmod 0755 /usr/local/bin/cloudflared.new && mv -f /usr/local/bin/cloudflared.new /usr/local/bin/cloudflared || return 1
  cf_installed || { echo "cloudflared binary not in PATH (/usr/local/bin)"; return 1; }
}

cf_install_pkg() {   # official Cloudflare package repo (apt / dnf / yum), binary fallback
  export DEBIAN_FRONTEND=noninteractive
  local ok=0
  case $PM in
    apt)
      # Cloudflare rotated its signing key: current one is cloudflare-public-v2.gpg
      # (old cloudflare-main.gpg makes 'apt-get update' fail with a signature error).
      if mkdir -p --mode=0755 /usr/share/keyrings \
         && curl --proto '=https' --tlsv1.2 -fsSL --retry 2 https://pkg.cloudflare.com/cloudflare-public-v2.gpg \
              -o /usr/share/keyrings/cloudflare-public-v2.gpg \
         && printf 'deb [signed-by=/usr/share/keyrings/cloudflare-public-v2.gpg] https://pkg.cloudflare.com/cloudflared any main\n' \
              >/etc/apt/sources.list.d/cloudflared.list; then
        rm -f /usr/share/keyrings/cloudflare-main.gpg
        # update may print errors for unrelated broken repos - only the install result matters
        apt_update
        apt-get install -y cloudflared >>"$LOG_FILE" 2>&1 && ok=1
      fi
      if (( ! ok )); then
        log "cloudflared apt install failed - removing repo and using GitHub binary"
        rm -f /etc/apt/sources.list.d/cloudflared.list /usr/share/keyrings/cloudflare-public-v2.gpg
        apt_update
      fi
      ;;
    dnf|yum)
      curl --proto '=https' --tlsv1.2 -fsSL --retry 2 https://pkg.cloudflare.com/cloudflared.repo \
        -o /etc/yum.repos.d/cloudflared.repo \
        && "$PM" install -y cloudflared >>"$LOG_FILE" 2>&1 && ok=1
      (( ok )) || { log "cloudflared rpm install failed - using GitHub binary"; rm -f /etc/yum.repos.d/cloudflared.repo; }
      ;;
  esac
  if ! cf_installed; then
    cf_install_bin || return 1
  fi
  cf_installed || { echo "cloudflared still missing after install"; return 1; }
  echo "cloudflared $(cloudflared --version 2>/dev/null | awk '{print $3}')"
}

# Asks for the tunnel token. You can paste ONLY the token, or the whole command
# Cloudflare shows you (sudo cloudflared service install <token>) - the token is picked out.
cf_ask_token() {
  [ -r /dev/tty ] || { echo "no terminal available"; return 1; }
  local raw tok
  printf '  %s%sPaste your Cloudflare Tunnel token%s\n' "$P" "$BLD" "$RST"
  printf '  %s(Zero Trust > Networks > Tunnels > your tunnel > Install connector)%s\n' "$DIM" "$RST"
  printf '  %s(token OR the full "sudo cloudflared service install ..." command - input is hidden; empty = cancel)%s\n\n' "$DIM" "$RST"
  while true; do
    printf '  %sToken:%s ' "$WHT" "$RST" >/dev/tty
    IFS= read -rs raw </dev/tty; printf '\n' >/dev/tty
    tok=$(printf '%s' "$raw" | awk '{print $NF}')
    [ -n "$tok" ] || { printf '  %sNo token entered - cancelled.%s\n' "$YEL" "$RST"; return 1; }
    if [[ $tok =~ ^[A-Za-z0-9_=+/-]{40,}$ ]]; then
      CF_TOKEN=$tok
      printf '  %s%s%s Token received (%s characters)\n' "$GRN" "$OK" "$RST" "${#tok}"
      return 0
    fi
    printf '  %sThat does not look like a Cloudflare tunnel token. Copy it again and retry.%s\n\n' "$YEL" "$RST"
  done
}

cf_has_systemd() { [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1; }

cf_service_install() {
  [ -n "${CF_TOKEN:-}" ] || { echo "no token provided"; return 1; }
  local out
  if cf_has_systemd; then
    if cf_service_exists; then cloudflared service uninstall >>"$LOG_FILE" 2>&1 || true; fi
    if ! out=$(cloudflared service install "$CF_TOKEN" 2>&1); then
      out=${out//"$CF_TOKEN"/***}                      # never show / log the token
      log "cloudflared service install failed: ${out##*$'\n'}"
      echo "service install failed: ${out##*$'\n'}"; return 1
    fi
    systemctl enable cloudflared >>"$LOG_FILE" 2>&1 || true
    systemctl restart cloudflared >>"$LOG_FILE" 2>&1 || systemctl start cloudflared >>"$LOG_FILE" 2>&1 || true
    echo "cloudflared service installed"
  else
    # No systemd (some containers / LXC): run the tunnel directly in the background
    pkill -x cloudflared >/dev/null 2>&1 || true
    mkdir -p /var/log
    setsid nohup cloudflared tunnel --no-autoupdate run --token "$CF_TOKEN" \
      >>/var/log/cloudflared.log 2>&1 </dev/null &
    disown 2>/dev/null || true
    log "no systemd - started cloudflared in background (log: /var/log/cloudflared.log)"
    echo "no systemd: tunnel started in background (will not auto-start after reboot)"
  fi
}

cf_verify() {
  local i
  for i in $(seq 1 25); do
    if cf_has_systemd; then
      systemctl is-active --quiet cloudflared 2>/dev/null && { echo "cloudflared service is running"; return 0; }
    else
      pgrep -x cloudflared >/dev/null 2>&1 && { echo "cloudflared is running (no systemd)"; return 0; }
    fi
    sleep 1
  done
  if cf_has_systemd; then echo "service not running - see: journalctl -u cloudflared -n 50 --no-pager"
  else echo "tunnel not running - see: tail -n 50 /var/log/cloudflared.log"; fi
  return 1
}

cf_open_hint() {
  printf '\n  %s%sFinish in the Cloudflare dashboard%s\n' "$P" "$BLD" "$RST"
  printf '  %sZero Trust > Networks > Tunnels > your tunnel > Public Hostname > Add:%s\n' "$DIM" "$RST"
  printf '  %sService HTTP -> localhost:%s   (this is the Mine Panel port)%s\n' "$DIM" "$PANEL_PORT" "$RST"
  printf '  %sLogs: journalctl -u cloudflared -f%s\n' "$DIM" "$RST"
}

install_cloudflare() {
  STAGE_TOTAL=5; STAGE_DONE=0; CF_TOKEN=""
  if cf_service_exists; then
    printf '  %s%s%s A Cloudflare tunnel service already exists on this VPS.\n' "$YEL" "$WRN" "$RST"
    ask_yn "Replace it with a new token?" || return 2
  elif ! cf_installed; then
    ROLLBACK_FN=rb_cf_fresh      # first install: Ctrl+C removes cloudflared + repo again
  fi
  printf '\n'
  stage    "Preflight: disk & network"  preflight "https://pkg.cloudflare.com/cloudflare-public-v2.gpg" || return 1
  stage    "Installing cloudflared"     cf_install_pkg || return 1
  stage_fg "Tunnel token"               cf_ask_token   || { CF_TOKEN=""; return 1; }
  stage    "Connecting tunnel (service)" cf_service_install || { CF_TOKEN=""; return 1; }
  CF_TOKEN=""
  stage    "Verifying tunnel"           cf_verify || return 1
  mark_installed cloudflare
  cf_open_hint
  return 0
}

reinstall_cloudflare() {
  STAGE_TOTAL=8; STAGE_DONE=0; CF_TOKEN=""
  if ! cf_installed && ! cf_service_exists; then
    printf '  %s%s%s Cloudflare is not installed yet. Use [1] Install first.\n' "$YEL" "$WRN" "$RST"; return 1
  fi
  printf '  %sThis removes cloudflared and the tunnel service, then installs everything again.%s\n' "$DIM" "$RST"
  printf '  %sYou need your Cloudflare tunnel token (asked first, before anything is removed).%s\n' "$DIM" "$RST"
  ask_yn "Reinstall Cloudflare now?" || return 2
  ABORT_MSG="Reinstall cancelled - Cloudflare may be removed now. Use [1] Install to set it up again."
  printf '\n'
  stage    "Preflight: disk & network"   preflight "https://pkg.cloudflare.com/cloudflare-public-v2.gpg" || return 1
  stage_fg "Tunnel token"                cf_ask_token   || { CF_TOKEN=""; return 1; }
  stage    "Removing tunnel service"     cf_service_remove || { CF_TOKEN=""; return 1; }
  stage    "Removing cloudflared"        cf_pkg_remove     || { CF_TOKEN=""; return 1; }
  stage    "Cleaning repo and config"    cf_clean          || { CF_TOKEN=""; return 1; }
  stage    "Installing cloudflared"      cf_install_pkg    || { CF_TOKEN=""; return 1; }
  stage    "Connecting tunnel (service)" cf_service_install || { CF_TOKEN=""; return 1; }
  CF_TOKEN=""
  stage    "Verifying tunnel"            cf_verify || return 1
  mark_installed cloudflare
  cf_open_hint
  return 0
}

cf_service_remove() {
  if cf_service_exists; then
    if cf_installed; then cloudflared service uninstall >>"$LOG_FILE" 2>&1 || true; fi
    systemctl stop cloudflared >>"$LOG_FILE" 2>&1 || true
    systemctl disable cloudflared >>"$LOG_FILE" 2>&1 || true
    rm -f /etc/systemd/system/cloudflared.service /etc/systemd/system/cloudflared-update.service /etc/systemd/system/cloudflared-update.timer
    systemctl daemon-reload >>"$LOG_FILE" 2>&1 || true
    echo "tunnel service removed"
  else
    pkill -x cloudflared >/dev/null 2>&1 && echo "background tunnel stopped" || echo "no tunnel service found"
  fi
}

cf_pkg_remove() {
  export DEBIAN_FRONTEND=noninteractive
  case $PM in
    apt)     if dpkg -s cloudflared >/dev/null 2>&1; then apt-get purge -y cloudflared >>"$LOG_FILE" 2>&1 || { echo "package removal failed (see log)"; return 1; }; fi ;;
    dnf|yum) if rpm -q cloudflared >/dev/null 2>&1; then "$PM" remove -y cloudflared >>"$LOG_FILE" 2>&1 || { echo "package removal failed (see log)"; return 1; }; fi ;;
  esac
  rm -f /usr/local/bin/cloudflared   # manual (binary) installs
  echo "cloudflared removed"
}

cf_clean() {
  rm -f /etc/apt/sources.list.d/cloudflared.list /usr/share/keyrings/cloudflare-main.gpg /usr/share/keyrings/cloudflare-public-v2.gpg /etc/yum.repos.d/cloudflared.repo /var/log/cloudflared.log
  rm -rf /etc/cloudflared
  rm -f "$STATE_DIR/cloudflare.installed"
  echo "repo, key and /etc/cloudflared cleaned"
}

cf_clean_full() {   # everything cf_clean does + the login/credential folders cloudflared leaves in the home directory
  cf_clean
  rm -rf /root/.cloudflared "${HOME:-/root}/.cloudflared"
  echo "repo, key, /etc/cloudflared and ~/.cloudflared cleaned"
}

rb_cf_fresh() { cf_service_remove; cf_pkg_remove; cf_clean; echo "half-done install removed"; return 0; }

uninstall_cloudflare() {
  STAGE_TOTAL=3; STAGE_DONE=0
  ABORT_MSG="Uninstall was interrupted - run Uninstall again to finish."
  if ! cf_installed && ! cf_service_exists; then
    printf '  %s%s%s Cloudflare is not installed - nothing to remove.\n' "$YEL" "$WRN" "$RST"; return 1
  fi
  printf '  %sThis stops the tunnel and removes cloudflared, its service and /etc/cloudflared.%s\n' "$DIM" "$RST"
  printf '  %sYour sites/panel stay on the VPS but will no longer be reachable through the tunnel.%s\n' "$DIM" "$RST"
  ask_yn "Uninstall Cloudflare now?" || return 2
  printf '\n'
  stage "Removing tunnel service"     cf_service_remove || return 1
  stage "Removing cloudflared"        cf_pkg_remove     || return 1
  stage "Cleaning repo and config"    cf_clean_full     || return 1
  return 0
}

run_cf_action() {  # title fn success_message
  REDRAW=""
  header_small "$1"
  box_row "Log: $LOG_FILE" "$DIM"
  box_bot
  log "=== BEGIN $1 ==="
  op_call "$2"; local rc=$?
  log "=== END $1 rc=$rc ==="
  printf '\n'
  case $rc in
    0) box_top; box_center "$3" "$GRN$BLD"; box_row "Log: $LOG_FILE" "$DIM"; box_bot ;;
    2) printf '  %s%s Cancelled - nothing was changed.%s\n' "$YEL" "$WRN" "$RST" ;;
    130) ;;   # Ctrl+C: op_call already cleaned up and explained what happened
    *) printf '  %s%sFAILED%s - see details above.\n  Log: %s\n' "$RED" "$BLD" "$RST" "$LOG_FILE" ;;
  esac
  press_any_key
}

draw_cf_menu() {
  header_small "CLOUDFLARE TUNNEL"
  box_row "Status : $(cf_status)" "$DIM"
  box_row "Needs  : root, internet, Cloudflare tunnel token" "$DIM"
  box_sep
  box_kv "[1]" "Install"   "Install cloudflared + connect with token"
  box_kv "[2]" "Uninstall" "Remove cloudflared and the tunnel"
  box_kv "[3]" "Reinstall" "Remove everything and install again"
  box_kv "[B]" "Back"      "Back to Main Menu"
  box_bot
  [ -n "$MSG" ] && printf '\n%*s%s%s%s\n' "$PAD" '' "$RED" "$MSG" "$RST"
  printf '\n%*s%sSelect option:%s ' "$PAD" '' "$P$BLD" "$RST"
}

module_cloudflare() {
  MSG=""; local first=1
  while true; do
    REDRAW=draw_cf_menu
    if (( first )); then draw_anim draw_cf_menu; first=0; else draw_cf_menu; fi
    read_key || exit 0
    MSG=""
    case $KEY in
      1) run_cf_action "CLOUDFLARE - INSTALL"   install_cloudflare   "CLOUDFLARE INSTALLED & CONNECTED" ;;
      2) run_cf_action "CLOUDFLARE - UNINSTALL" uninstall_cloudflare "CLOUDFLARE UNINSTALLED" ;;
      3) run_cf_action "CLOUDFLARE - REINSTALL" reinstall_cloudflare "CLOUDFLARE REINSTALLED & CONNECTED" ;;
      b|B) return 0 ;;
      0|q|Q) do_exit ;;
      $'\e') drain_esc; MSG="Invalid input. Use 1, 2, 3 or B." ;;
      "") MSG="Please press 1, 2, 3 or B." ;;
      *) MSG="Invalid option '${KEY//[^[:print:]]/?}'. Use 1, 2, 3 or B." ;;
    esac
  done
}

# ============================================================================
#  MODULE 4: WINGS NODE  (use this VPS as a panel node, like Pterodactyl Wings)
#  Panel: Admin > Nodes > Add remote node  ->  gives a subdomain + a token.
#  Here: installs the wings service on 127.0.0.1:1111. A Cloudflare tunnel public hostname
#  (e.g. wings.zyexnode.indevs.in -> http://localhost:1111) is how the panel reaches it.
#  Control it with:  systemctl start|status|restart wings
# ============================================================================
WINGS_FQDN=""; WINGS_TOKEN=""
WINGS_ZIP_URL="${MFX_WINGS_ZIP:-$PANEL_ZIP_URL}"   # wings/ lives inside the same minepanel.zip (a zip with only the wings folder works too)
WINGS_HOME="${MFX_WINGS_HOME:-/opt/wings}"
WINGS_ETC=/etc/wings
WINGS_DATA=/var/lib/wings
WINGS_PORT="${MFX_WINGS_PORT:-1111}"
WINGS_UNIT="${MFX_WINGS_UNIT:-/etc/systemd/system/wings.service}"
WINGS_UNIT="${MFX_WINGS_UNIT:-/etc/systemd/system/wings.service}"
RB_WINGS_USER_PRE=0
wings_installed() { [ -f "$WINGS_UNIT" ] && [ -f "$WINGS_HOME/wings.js" ]; }
wings_env_get()   { sed -n "s/^$1=//p" "$WINGS_ETC/wings.env" 2>/dev/null | head -n1; }
wings_has_systemd() { [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1; }

wings_status() {
  if ! wings_installed; then echo "not installed"; return; fi
  if systemctl is-active --quiet wings 2>/dev/null; then echo "running"; else echo "installed - stopped"; fi
}

wings_check_os() {
  [ "$PM" = apt ] || { echo "Wings Node supports Ubuntu / Debian (apt) only."; return 1; }
  wings_has_systemd || { echo "systemd is needed for the wings service (this looks like a container without systemd)."; return 1; }
  echo "apt + systemd"
}

wings_port_free() {   # a fresh install needs the port; our own wings may already hold it (update)
  command -v ss >/dev/null 2>&1 || { echo "port check skipped"; return 0; }
  if ss -ltnH "sport = :$WINGS_PORT" 2>/dev/null | grep -q . && ! systemctl is-active --quiet wings 2>/dev/null; then
    echo "port $WINGS_PORT is already used by another program (set MFX_WINGS_PORT to use another one)"; return 1
  fi
  echo "port $WINGS_PORT is free"
}

wings_deps() {   # only Node.js 22 (no Python / Java needed to be a node for now)
  export DEBIAN_FRONTEND=noninteractive
  apt_update
  apt-get install -y curl ca-certificates gnupg unzip >>"$LOG_FILE" 2>&1 || { echo "could not install base packages (see log)"; return 1; }
  local ok=0
  if command -v node >/dev/null 2>&1; then
    node -e 'const [a,b]=process.versions.node.split(".").map(Number);process.exit(a>22||(a===22&&b>=13)?0:1)' && ok=1
  fi
  if [ "$ok" = 0 ]; then
    curl -fsSL https://deb.nodesource.com/setup_22.x 2>>"$LOG_FILE" | bash - >>"$LOG_FILE" 2>&1 || { echo "Node.js repository setup failed (see log)"; return 1; }
    apt-get install -y nodejs >>"$LOG_FILE" 2>&1 || { echo "Node.js install failed (see log)"; return 1; }
  fi
  echo "node $(node -v)"
}

wings_fetch() {   # download the zip -> $TMP/wings-src (only the wings/ folder is used)
  [[ $WINGS_ZIP_URL == https://* ]] || { echo "Refusing non-HTTPS zip URL: $WINGS_ZIP_URL"; return 1; }
  command -v unzip >/dev/null 2>&1 || { apt_update; apt-get install -y unzip >>"$LOG_FILE" 2>&1; }
  command -v unzip >/dev/null 2>&1 || { echo "unzip could not be installed (see log)"; return 1; }
  local tmp z f
  tmp=$(mktemp -d) || return 1
  z="$tmp/wings.zip"
  curl --proto '=https' --proto-redir '=https' --tlsv1.2 -fsSL --connect-timeout 10 --max-time 180 -o "$z" "$WINGS_ZIP_URL" \
    || { rm -rf "$tmp"; echo "Cannot download $WINGS_ZIP_URL"; return 1; }
  unzip -tq "$z" >/dev/null 2>&1 || { rm -rf "$tmp"; echo "Downloaded file is not a valid zip (wrong link?)"; return 1; }
  unzip -q "$z" -d "$tmp/x" || { rm -rf "$tmp"; echo "unzip failed"; return 1; }
  f=$(find "$tmp/x" -type f -name wings.js -path '*wings/wings.js' | head -n1)
  [ -n "$f" ] || f=$(find "$tmp/x" -maxdepth 2 -type f -name wings.js | head -n1)
  [ -n "$f" ] || { rm -rf "$tmp"; echo "wings.js not found in the zip (put the wings folder in $WINGS_ZIP_URL)"; return 1; }
  rm -rf "$TMP/wings-src"; mkdir -p "$TMP/wings-src" && cp -a "$(dirname "$f")"/. "$TMP/wings-src"/ || { rm -rf "$tmp"; echo "copy failed"; return 1; }
  rm -rf "$tmp"
  node --check "$TMP/wings-src/wings.js" 2>>"$LOG_FILE" || { echo "wings.js has a syntax error (broken download?)"; return 1; }
  echo "wings $(sed -n "s/^const VERSION = '\(.*\)';/\1/p" "$TMP/wings-src/wings.js" | head -n1) downloaded"
}

wings_ask() {   # foreground: node subdomain + token. MFX_WINGS_FQDN / MFX_WINGS_TOKEN skip the questions.
  [ -r /dev/tty ] || { echo "no terminal available"; return 1; }
  local re_host='^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$' raw h t
  h=${MFX_WINGS_FQDN:-}; t=${MFX_WINGS_TOKEN:-}
  printf '  %s%sNode details%s %s(from the panel: Admin > Nodes > your node > Setup)%s\n\n' "$P" "$BLD" "$RST" "$DIM" "$RST"
  h=$(printf '%s' "$h" | tr 'A-Z' 'a-z')
  while ! [[ $h =~ $re_host ]]; do
    printf '  %sNode subdomain%s %s(e.g. wings.zyexnode.indevs.in - empty = cancel)%s\n  %s>%s ' "$WHT" "$RST" "$DIM" "$RST" "$WHT" "$RST" >/dev/tty
    IFS= read -r raw </dev/tty
    h=$(printf '%s' "$raw" | awk '{print $NF}' | tr 'A-Z' 'a-z'); h=${h#https://}; h=${h%%/*}
    [ -n "$h" ] || { printf '  %sNo subdomain entered - cancelled.%s\n' "$YEL" "$RST"; return 1; }
    [[ $h =~ $re_host ]] || printf '  %sThat is not a host name (use only the subdomain, no port or path).%s\n\n' "$YEL" "$RST"
  done
  while ! [[ $t =~ ^mfxw_[A-Za-z0-9]{32,128}$ ]]; do
    printf '  %sNode token%s %s(starts with mfxw_ - hidden, empty = cancel)%s\n  %s>%s ' "$WHT" "$RST" "$DIM" "$RST" "$WHT" "$RST" >/dev/tty
    IFS= read -rs raw </dev/tty; printf '\n' >/dev/tty
    t=$(printf '%s' "$raw" | awk '{print $NF}')
    [ -n "$t" ] || { printf '  %sNo token entered - cancelled.%s\n' "$YEL" "$RST"; return 1; }
    [[ $t =~ ^mfxw_[A-Za-z0-9]{32,128}$ ]] || printf '  %sThat does not look like a node token. Copy it again from the panel.%s\n\n' "$YEL" "$RST"
  done
  WINGS_FQDN=$h; WINGS_TOKEN=$t
  printf '  %s%s%s Subdomain %s, token received (%s characters)\n' "$GRN" "$OK" "$RST" "$WINGS_FQDN" "${#WINGS_TOKEN}"
  return 0
}

wings_files() {   # code -> /opt/wings (owned by root: the wings user can run it, not change it)
  id wings >/dev/null 2>&1 || useradd --system --no-create-home --home-dir "$WINGS_DATA" --shell /usr/sbin/nologin wings || { echo "could not create user wings"; return 1; }
  mkdir -p "$WINGS_HOME" "$WINGS_DATA" || return 1
  find "$WINGS_HOME" -mindepth 1 -delete 2>/dev/null
  cp -a "$TMP/wings-src"/. "$WINGS_HOME"/ || { echo "copy failed"; return 1; }
  chown -R root:root "$WINGS_HOME"; chmod -R go-w "$WINGS_HOME"
  chown wings:wings "$WINGS_DATA"; chmod 750 "$WINGS_DATA"
  echo "installed in $WINGS_HOME"
}

wings_config() {   # /etc/wings/wings.env  (root only; systemd passes it to the service). An update keeps the existing file.
  mkdir -p "$WINGS_ETC" && chmod 750 "$WINGS_ETC" || return 1
  if [ -n "$WINGS_TOKEN" ]; then
    ( umask 077; printf '# MineFlareX Wings - written by the installer. Restart after changes: systemctl restart wings\nWINGS_HOST=127.0.0.1\nWINGS_PORT=%s\nWINGS_FQDN=%s\nWINGS_DATA=%s\nWINGS_TOKEN=%s\n' \
      "$WINGS_PORT" "$WINGS_FQDN" "$WINGS_DATA" "$WINGS_TOKEN" >"$WINGS_ETC/wings.env" ) || { echo "could not write $WINGS_ETC/wings.env"; return 1; }
    chmod 600 "$WINGS_ETC/wings.env"; chown root:root "$WINGS_ETC/wings.env"
    echo "config written to $WINGS_ETC/wings.env (mode 600)"
  else
    [ -f "$WINGS_ETC/wings.env" ] || { echo "no config found: run Reinstall to enter subdomain + token"; return 1; }
    echo "existing config kept"
  fi
}

wings_service() {
  local node; node=$(command -v node) || { echo "node not found"; return 1; }
  cat >"$WINGS_UNIT" <<UNIT
[Unit]
Description=MineFlareX Wings (panel node daemon)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=wings
Group=wings
WorkingDirectory=$WINGS_HOME
EnvironmentFile=$WINGS_ETC/wings.env
ExecStart=$node $WINGS_HOME/wings.js
Restart=always
RestartSec=3
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=full
ProtectHome=true
ReadWritePaths=$WINGS_DATA
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
UNIT
  systemctl daemon-reload
  systemctl enable wings >/dev/null 2>&1
  systemctl restart wings || { echo "systemctl restart wings failed - see: journalctl -u wings -n 50 --no-pager"; return 1; }
  echo "service wings enabled and started"
}

wings_verify() {   # the daemon must answer on localhost with the token
  local i code tok port
  tok=$(wings_env_get WINGS_TOKEN); port=$(wings_env_get WINGS_PORT); port=${port:-$WINGS_PORT}
  for i in $(seq 1 20); do
    code=$(printf 'header = "Authorization: Bearer %s"\n' "$tok" | curl -s -m 3 -K - -o /dev/null -w '%{http_code}' "http://127.0.0.1:$port/api/health" 2>/dev/null)
    [ "$code" = 200 ] && { echo "wings answers on 127.0.0.1:$port"; return 0; }
    sleep 1
  done
  echo "wings did not answer - see: journalctl -u wings -n 50 --no-pager"; return 1
}

wings_public_code() {   # HTTP code of https://<subdomain>/api/health with the token ("000" = not reachable)
  local h tok; h=$(wings_env_get WINGS_FQDN); tok=$(wings_env_get WINGS_TOKEN)
  [ -n "$h" ] || { echo 000; return; }
  local code
  code=$(printf 'header = "Authorization: Bearer %s"\n' "$tok" | curl -s -m 8 -K - -o /dev/null -w '%{http_code}' "https://$h/api/health" 2>/dev/null)
  echo "${code:-000}"   # curl prints 000 itself when it cannot connect
}

wings_open_hint() {
  local h port code; h=$(wings_env_get WINGS_FQDN); port=$(wings_env_get WINGS_PORT); port=${port:-$WINGS_PORT}
  printf '\n'
  code=$(wings_public_code)
  if [ "$code" = 200 ]; then
    printf '  %s%s%s Tunnel works: https://%s reaches wings. The node shows ONLINE in the panel within 15 seconds.\n' "$GRN" "$OK" "$RST" "$h"
  else
    printf '  %sNext: in your Cloudflare tunnel add a public hostname (Zero Trust > Networks > Tunnels):%s\n' "$DIM" "$RST"
    printf '    %sHostname %s   Service HTTP -> localhost:%s%s\n' "$WHT" "$h" "$port" "$RST"
    cf_installed || printf '  %sNo tunnel on this VPS yet: main menu > [4] CLOUDFLARE installs it with your tunnel token.%s\n' "$DIM" "$RST"
    printf '  %s(public check now: HTTP %s - it turns 200 once the hostname points to localhost:%s)%s\n' "$DIM" "$code" "$port" "$RST"
  fi
  printf '  %sControl wings:%s\n    %ssystemctl start wings   |   systemctl status wings   |   systemctl restart wings%s\n    %sjournalctl -u wings -f   (live log)   |   menu [5] shows the status here%s\n' "$DIM" "$RST" "$WHT" "$RST" "$DIM" "$RST"
}

wings_remove_service() {
  systemctl stop wings >>"$LOG_FILE" 2>&1 || true
  systemctl disable wings >>"$LOG_FILE" 2>&1 || true
  rm -f "$WINGS_UNIT"
  systemctl daemon-reload >>"$LOG_FILE" 2>&1 || true
  echo "wings service stopped and removed"
}
wings_remove_files() { app_remove_dir "$WINGS_HOME"; app_remove_dir "$WINGS_ETC"; app_remove_dir "$WINGS_DATA"; }
wings_remove_user() {
  id wings >/dev/null 2>&1 || { echo "no system user to remove"; return 0; }
  userdel -f wings >>"$LOG_FILE" 2>&1 || userdel wings >>"$LOG_FILE" 2>&1 || { echo "could not remove user wings (see log)"; return 1; }
  echo "user wings removed"
}
rb_wings_fresh() {   # Ctrl+C during a first install: remove what this run created
  wings_remove_service; rm -rf "${WINGS_HOME:?}" "${WINGS_ETC:?}" "${WINGS_DATA:?}"
  (( RB_WINGS_USER_PRE )) || wings_remove_user
  rm -f "$STATE_DIR/wings-node.installed"; rmdir "$INSTALL_ROOT" 2>/dev/null
  echo "half-done install removed"; return 0
}
rb_wings_update() { systemctl start wings >>"$LOG_FILE" 2>&1; echo "wings started again"; return 0; }

wings_flow() {   # fresh | update   (STAGE_TOTAL is set by the caller)
  local mode=$1
  printf '\n'
  stage "Preflight: disk & network" preflight "$WINGS_ZIP_URL" || return 1
  stage "Checking system (Ubuntu / Debian)" wings_check_os || return 1
  stage "Installing Node.js" wings_deps || return 1
  stage "Downloading wings" wings_fetch || return 1
  if [ "$mode" = fresh ]; then
    stage "Checking port $WINGS_PORT" wings_port_free || return 1
    stage_fg "Subdomain + node token" wings_ask || { WINGS_TOKEN=""; return 1; }
  fi
  stage "Installing wings files" wings_files || return 1
  stage "Writing config" wings_config || { WINGS_TOKEN=""; return 1; }
  WINGS_TOKEN=""
  stage "Starting wings service" wings_service || return 1
  stage "Verifying wings" wings_verify || return 1
  mark_installed wings-node
  wings_open_hint
  return 0
}

install_wings() {
  if wings_installed; then
    printf '  %s%s%s Wings is already installed - this will UPDATE it (config and token are kept).\n' "$YEL" "$WRN" "$RST"
    ask_yn "Update now?" || return 2
    update_wings; return $?
  fi
  STAGE_TOTAL=10; STAGE_DONE=0
  RB_WINGS_USER_PRE=0; id wings >/dev/null 2>&1 && RB_WINGS_USER_PRE=1
  ROLLBACK_FN=rb_wings_fresh
  wings_flow fresh
}

update_wings() {
  wings_installed || { printf '  %s%s%s Wings is not installed - use Start Install first.\n' "$YEL" "$WRN" "$RST"; return 1; }
  STAGE_TOTAL=8; STAGE_DONE=0
  ABORT_MSG="Update cancelled - run Update again to finish. Your config was kept."
  ROLLBACK_FN=rb_wings_update
  wings_flow update
}

reinstall_wings() {
  STAGE_TOTAL=12; STAGE_DONE=0
  printf '  %sThis removes the wings service and config, then installs it again.%s\n' "$DIM" "$RST"
  printf '  %sYou need the subdomain + node token again (use this after "New token" in the panel).%s\n' "$DIM" "$RST"
  ask_yn "Reinstall Wings now?" || return 2
  ABORT_MSG="Reinstall was interrupted - run Install again to finish it."
  RB_WINGS_USER_PRE=1
  printf '\n'
  stage "Stopping + removing old wings" wings_remove_service || return 1
  stage "Removing old files" wings_remove_files || return 1
  ROLLBACK_FN=rb_wings_fresh
  wings_flow fresh
}

uninstall_wings() {
  STAGE_TOTAL=4; STAGE_DONE=0
  ABORT_MSG="Uninstall was interrupted - run Uninstall again to finish."
  if ! wings_installed && [ ! -e "$WINGS_HOME" ] && [ ! -e "$WINGS_ETC" ] && ! id wings >/dev/null 2>&1; then
    printf '  %s%s%s Wings is not installed - nothing to remove.\n' "$YEL" "$WRN" "$RST"; return 1
  fi
  printf '  %sThis stops wings and DELETES %s, %s and %s.%s\n' "$RED" "$WINGS_HOME" "$WINGS_ETC" "$WINGS_DATA" "$RST"
  printf '  %sThe node shows OFFLINE in the panel afterwards (delete it there too). Node.js stays installed.%s\n\n' "$DIM" "$RST"
  ask_yn "Uninstall Wings now?" || return 2
  printf '\n'
  stage "Stopping wings service" wings_remove_service || return 1
  stage "Deleting wings files + config" wings_remove_files || return 1
  stage "Removing system user" wings_remove_user || return 1
  stage "Cleaning leftovers" uni_leftovers wings-node || return 1
  return 0
}

wings_status_screen() {   # [5] in the Wings menu: live status + start / restart / stop
  local k
  while true; do
    REDRAW=""
    header_small "WINGS NODE - STATUS"
    box_row "Service : $(wings_status)" "$DIM"
    box_row "Local   : 127.0.0.1:$(wings_env_get WINGS_PORT)" "$DIM"
    box_row "Public  : https://$(wings_env_get WINGS_FQDN)" "$DIM"
    box_bot
    printf '\n'
    if wings_installed; then
      systemctl status wings --no-pager -n 6 2>&1 | cut -c1-$((COLS - 4)) | sed 's/^/  /'
      printf '\n  %sPublic tunnel check:%s HTTP %s %s(200 = the panel can reach this node)%s\n' "$DIM" "$RST" "$(wings_public_code)" "$DIM" "$RST"
    else
      printf '  %sWings is not installed.%s\n' "$YEL" "$RST"
    fi
    printf '\n  %s[S]%s start   %s[R]%s restart   %s[X]%s stop   %s[any other key]%s back  ' "$WHT" "$DIM" "$WHT" "$DIM" "$WHT" "$DIM" "$WHT" "$RST"
    read_key || exit 0
    case $KEY in
      s|S) systemctl start wings >>"$LOG_FILE" 2>&1; sleep 1 ;;
      r|R) systemctl restart wings >>"$LOG_FILE" 2>&1; sleep 1 ;;
      x|X) systemctl stop wings >>"$LOG_FILE" 2>&1; sleep 1 ;;
      *) return 0 ;;
    esac
  done
}

module_wings_node() {
  CUR_INFO=("Wings Node (use this VPS as a panel node, like Pterodactyl)"
            "Needs  : subdomain + token from Admin > Nodes > Add remote node"
            "Steps  : install Node.js, start wings on 127.0.0.1:$WINGS_PORT"
            "Tunnel : Cloudflare public hostname -> http://localhost:$WINGS_PORT"
            "Control: systemctl start | status | restart wings  (menu [5])"
            "Update : [3] keeps config  -  [4] Reinstall asks the token again"
            "Uninst : [6] removes wings (Node.js stays)")
  CUR_USR_L="Status"; CUR_USR_D="Live status, start / restart / stop wings"
  module_menu wings-node "WINGS NODE" install_wings update_wings reinstall_wings wings_status_screen uninstall_wings
  CUR_USR_L=""; CUR_USR_D=""
}

# ----------------------------------------------------------------------------
#  Welcome + main menu
# ----------------------------------------------------------------------------
screen_welcome() {
  header_full
  local os cpu ram disk
  os=$( (. /etc/os-release 2>/dev/null; echo "${PRETTY_NAME:-Linux}") )
  cpu=$(nproc 2>/dev/null || echo "?")
  ram=$(awk '/MemTotal/{printf "%d MB", $2/1024}' /proc/meminfo 2>/dev/null)
  disk=$(df -Ph / | awk 'NR==2{print $4}')
  box_blank
  box_grad "WELCOME TO MINEFLAREX"
  box_blank
  box_info "System" "$os"
  box_info "CPU" "$cpu core(s)"
  box_info "Memory" "$ram"
  box_info "Disk" "$disk free"
  box_info "Virt" "${VIRT_LABEL:-none}"
  box_info "Log" "$LOG_FILE"
  box_blank
  box_center "Fast  ·  Secure  ·  One-command setup" "$P"
  box_bot
  printf '\n\n'
  welcome_prompt 0
}

welcome_prompt() {   # frame  (pulses between dim and bright)
  local t="Press any key to open the main menu" c
  if (( $1 % 2 )); then c="$WHT$BLD"; else c="$DIM"; fi
  printf '\r\e[K%*s%s%s%s' "$(( PAD + (W - ${#t}) / 2 ))" '' "$c" "$t" "$RST"
}

wait_key_pulse() {   # waits for a key while the prompt pulses; handles terminal resize
  local i=0 k rc
  while true; do
    IFS= read -rsn1 -t 0.45 k </dev/tty; rc=$?
    if (( rc == 0 )); then KEY=$k; return 0
    elif (( rc > 128 )); then
      if (( RESIZED )); then RESIZED=0; update_dims; screen_welcome; fi
      i=$(( i + 1 )); welcome_prompt "$i"
    else KEY=""; return 1; fi
  done
}

mm_status() {  # label text state(1 ok / 2 warn / 0 off)
  local lab dot c txt=$2
  printf -v lab '%-14s' "$1"
  case $3 in 1) c=$GRN; dot=$DOT ;; 2) c=$YEL; dot=$DOT ;; *) c=$DIM; dot=$DOT0 ;; esac
  box_raw_l "${DIM}${lab}${RST}${c}${dot} ${txt}${RST}" $(( 14 + ${#dot} + 1 + ${#txt} ))
}

# ----------------------------------------------------------------------------
#  Keep Alive: background loop that creates, edits and deletes a small file
# ----------------------------------------------------------------------------
KA_DIR="$INSTALL_ROOT/keepalive"
KA_UNIT="/etc/systemd/system/mfx-keepalive.service"

ka_systemd() { [ -d /run/systemd/system ]; }
ka_pid_ok() { [ -f "$KA_DIR/pid" ] && grep -qs "worker.sh" "/proc/$(cat "$KA_DIR/pid")/cmdline"; }
ka_running() {
  if ka_systemd; then systemctl is-active --quiet mfx-keepalive 2>/dev/null; else ka_pid_ok; fi
}

ka_start() {
  mkdir -p "$KA_DIR" || return 1
  cat >"$KA_DIR/worker.sh" <<'KAW'
#!/usr/bin/env bash
cd "$(dirname "$0")" || exit 1
echo $$ > pid
while true; do
  head -c 2048 /dev/urandom | base64 > temp.txt; sleep 20
  date >> temp.txt; sleep 20
  rm -f temp.txt; sleep 20
done
KAW
  if ka_systemd; then
    cat >"$KA_UNIT" <<KAU
[Unit]
Description=MineFlareX Keep Alive

[Service]
ExecStart=/usr/bin/env bash $KA_DIR/worker.sh
Restart=always
Nice=19

[Install]
WantedBy=multi-user.target
KAU
    systemctl daemon-reload && systemctl enable --now mfx-keepalive >>"$LOG_FILE" 2>&1
  elif ! ka_pid_ok; then
    nohup setsid bash "$KA_DIR/worker.sh" >/dev/null 2>&1 </dev/null &
    sleep 1
    ka_pid_ok
  fi
}

ka_stop() {
  if ka_systemd; then
    [ -f "$KA_UNIT" ] && systemctl disable --now mfx-keepalive >>"$LOG_FILE" 2>&1
    rm -f "$KA_UNIT"; systemctl daemon-reload
  elif ka_pid_ok; then
    kill -- "-$(cat "$KA_DIR/pid")" 2>/dev/null
  fi
  rm -rf "$KA_DIR"
}

draw_ka_menu() {
  header_small "KEEP ALIVE"
  if ka_running; then box_info "Status" "running"; else box_info "Status" "stopped"; fi
  box_sep
  box_kv "[1]" "Start" "Run in background"
  box_kv "[2]" "Stop"  "Stop and remove"
  box_kv "[B]" "Back"  "Back to Main Menu"
  box_bot
  [ -n "$MSG" ] && printf '\n%*s%s%s%s\n' "$PAD" '' "$YEL" "$MSG" "$RST"
  printf '\n%*s%sEnter choice [1-2, B=Back]:%s ' "$PAD" '' "$P$BLD" "$RST"
}

module_keepalive() {
  MSG=""
  while true; do
    REDRAW=draw_ka_menu
    draw_ka_menu
    read_key || exit 0
    MSG=""
    case $KEY in
      1) if [ "$(id -u)" != 0 ]; then MSG="Run the installer as root (sudo)."
         elif ka_start; then MSG="Keep Alive started."
         else MSG="Could not start. See $LOG_FILE"; fi ;;
      2) if [ "$(id -u)" != 0 ]; then MSG="Run the installer as root (sudo)."
         else ka_stop; MSG="Keep Alive stopped."; fi ;;
      b|B|0) MSG=""; return 0 ;;
      *) MSG="Please press 1, 2 or B." ;;
    esac
  done
}

draw_main_menu() {
  header_full
  box_blank
  box_grad "SELECT AN OPTION"
  box_blank
  local i1="" i2="" i3="" i4="" i5="" i0="" st
  if (( UTF )); then i1="◆ "; i2="▣ "; i3="❖ "; i4="◉ "; i5="◈ "; i0="✕ "; fi
  box_kv "[1]" "${i1}BVM VPS BOT"   "VPS automation bot"
  box_kv "[2]" "${i2}MINE PANEL"    "Minecraft + Bot hosting panel"
  box_kv "[3]" "${i3}BVM PANEL"     "Web panel for the BVM bot"
  box_kv "[4]" "${i4}CLOUDFLARE"    "Tunnel (install / reinstall / uninstall)"
  box_kv "[5]" "${i5}WINGS NODE"    "Use this VPS as a panel node"
  box_kv "[6]" "${i5}KEEP ALIVE"    "Background file loop (24/7)"
  box_blank
  box_sep
  if [ -d "$BOT_DIR/.git" ]; then mm_status "BVM VPS BOT" "installed" 1; else mm_status "BVM VPS BOT" "not installed" 0; fi
  if panel_installed; then
    if systemctl is-active --quiet minepanel 2>/dev/null; then mm_status "MINE PANEL" "running" 1; else mm_status "MINE PANEL" "installed - stopped" 2; fi
  else mm_status "MINE PANEL" "not installed" 0; fi
  if bvmp_installed; then mm_status "BVM PANEL" "installed" 1; else mm_status "BVM PANEL" "not installed" 0; fi
  st=$(cf_status)
  case $st in *"not installed"*) mm_status "CLOUDFLARE" "not installed" 0 ;; *"tunnel running"*) mm_status "CLOUDFLARE" "tunnel running" 1 ;; *) mm_status "CLOUDFLARE" "$st" 2 ;; esac
  st=$(wings_status)
  case $st in "not installed") mm_status "WINGS NODE" "not installed" 0 ;; running) mm_status "WINGS NODE" "running" 1 ;; *) mm_status "WINGS NODE" "$st" 2 ;; esac
  if ka_running; then mm_status "KEEP ALIVE" "running" 1; else mm_status "KEEP ALIVE" "off" 0; fi
  box_sep
  box_kv "[0]" "${i0}EXIT" ""
  box_row "Just press the number - no Enter needed" "$DIM"
  box_bot
  [ -n "$MSG" ] && printf '\n%*s%s%s%s\n' "$PAD" '' "$RED" "$MSG" "$RST"
  printf '\n%*s%sEnter choice [1-6, 0=Exit]:%s ' "$PAD" '' "$P$BLD" "$RST"
}

main_menu() {
  header_full
  box_center "$( (( UTF )) && printf "◈  SELECT AN INSTALLATION  ◈" || printf "SELECT AN INSTALLATION")" "$P$BLD"
  box_blank
  local i1="" i2="" i3="" i4="" i0=""
  if (( UTF )); then i1="◆ "; i2="▣ "; i3="❖ "; i4="◉ "; i0="✕ "; fi
  box_kv "[1]" "${i1}BVM VPS BOT"   "VPS automation bot"
  box_kv "[2]" "${i2}MINE PANEL"    "Minecraft + Bot hosting panel"
  box_kv "[3]" "${i3}BVM PANEL"     "Web panel for the BVM bot"
  box_kv "[4]" "${i4}CLOUDFLARE"    "Cloudflare tunnel (install / reinstall / uninstall)"
  box_blank
  box_kv "[0]" "${i0}EXIT" ""
  box_blank
  box_row "Just press the number - no Enter needed" "$DIM"
  box_bot
  [ -n "$MSG" ] && printf '\n%*s%s%s%s\n' "$PAD" '' "$RED" "$MSG" "$RST"
  printf '\n%*s%sEnter choice [1-4, 0=Exit]:%s ' "$PAD" '' "$P$BLD" "$RST"
}

main_menu() {
  MSG=""; local first=1
  while true; do
    STAGE_TOTAL=0; STAGE_DONE=0
    REDRAW=draw_main_menu
    if (( first )); then draw_anim draw_main_menu; first=0; else draw_main_menu; fi
    read_key || exit 0
    MSG=""
    case $KEY in
      1) module_bvm_bot ;;
      2) module_mine_panel ;;
      3) module_bvm_panel ;;
      4) module_cloudflare ;;
      5) module_wings_node ;;
      6) module_keepalive ;;
      0|q|Q) do_exit ;;
      $'\e') drain_esc; MSG="Invalid input. Please press 1, 2, 3, 4, 5, 6 or 0." ;;
      "") MSG="Please press 1, 2, 3, 4, 5, 6 or 0." ;;
      *) MSG="Invalid option '${KEY//[^[:print:]]/?}'. Please press 1, 2, 3, 4, 5, 6 or 0." ;;
    esac
  done
}

# ----------------------------------------------------------------------------
main() {
  trap cleanup EXIT
  trap on_int INT                  # Ctrl+C: cancels the running operation (or leaves the menus)
  trap 'exit 143' TERM
  trap 'RESIZED=1' WINCH
  setup_locale
  setup_theme
  update_dims
  enter_fullscreen          # theme colors + black full screen from the very first moment
  # Pick a writable temp dir: $TMPDIR, /tmp, /var/tmp, $PREFIX/tmp (Termux), $HOME - first one that works
  TMP=""
  for _d in "${TMPDIR:-}" /tmp /var/tmp "${PREFIX:-}/tmp" "$HOME"; do
    [ -n "$_d" ] || continue
    [ -d "$_d" ] || mkdir -p "$_d" 2>/dev/null || continue
    [ -w "$_d" ] || continue
    TMP=$(mktemp -d "$_d/mineflarex.XXXXXX" 2>/dev/null) && break
    TMP=""
  done
  [ -n "$TMP" ] || { leave_fullscreen; echo "mktemp failed: no writable temp directory (tried TMPDIR, /tmp, /var/tmp, HOME)"; exit 1; }
  build_logo
  detect_pm || true
  boot
  REDRAW=screen_welcome
  BOX_DELAY=0.02; screen_welcome; BOX_DELAY=0
  wait_key_pulse || exit 0
  main_menu
}

main "$@"
