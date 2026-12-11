#!/bin/sh
set -eu

REPO_OWNER="kkskcs"
REPO_NAME="pair-programming-skills"
REPO_BRANCH="main"
TARBALL_URL="https://github.com/${REPO_OWNER}/${REPO_NAME}/archive/refs/heads/${REPO_BRANCH}.tar.gz"

USE_LINK=0           # 1 to symlink when running from local repo
FORCE=0              # 1 to overwrite even when already at latest version
ACTION=""            # "" | all | install | uninstall | clean
HARNESSES=""         # space-separated: claude gemini codex cursor agents
CUSTOM_TARGET=""
SELECTED_SKILLS=""
TMP_DIR=""
SRC_DIR=""
SKILLS_DIR=""
IS_LOCAL_SRC=0

cleanup() {
  if [ -n "$TMP_DIR" ] && [ -d "$TMP_DIR" ]; then
    rm -rf "$TMP_DIR"
  fi
}
trap cleanup EXIT INT TERM

usage() {
  cat <<EOF
Pair Programming Skills Manager (${REPO_OWNER}/${REPO_NAME})

Usage:
  curl -fsSL https://raw.githubusercontent.com/${REPO_OWNER}/${REPO_NAME}/${REPO_BRANCH}/install.sh | sh
  curl -fsSL https://raw.githubusercontent.com/${REPO_OWNER}/${REPO_NAME}/${REPO_BRANCH}/install.sh | sh -s -- [OPTIONS] [SKILL...]

Harness options (can be combined):
  --agy               Antigravity (~/.gemini/config/skills)
  --claude            Claude Code (~/.claude/skills)
  --codex             Codex (~/.codex/skills)
  --cursor            Cursor (~/.cursor/skills)
  --copilot           GitHub Copilot (~/.copilot/skills)
  --kiro              Kiro (~/.kiro/skills)
  --cline             Cline (~/.cline/skills)
  --kimi              Kimi Code (~/.kimi-code/skills)
  --pi                Pi (~/.agents/skills)
  --opencode          OpenCode (~/.agents/skills)
  --agents            Shared .agents (~/.agents/skills)
  --target <dir>      Custom target directory

Mode options:
  --link              Symlink instead of copy (local repo execution only)
  -f, --force         Overwrite even if already at latest version
  -a, --all           Install/update all active skills non-interactively
  --reinstall         Force reinstall specified skills (or all if none specified)
  -u, --uninstall     Uninstall specified skills (or all if none specified)
  --clean             Remove deprecated/removed pp-* skills from target
  -h, --help          Show this help message

Examples:
  ./install.sh
  ./install.sh --claude --all
  ./install.sh --agy pp-specify pp-architect
  ./install.sh --claude --uninstall pp-plan
EOF
}

log() {
  printf '%s\n' "$*"
}

err() {
  printf 'Error: %s\n' "$*" >&2
}

has_tty() {
  [ -r /dev/tty ] && [ -w /dev/tty ]
}

prompt_read() {
  _var="$1"
  _msg="$2"
  printf '%s' "$_msg" > /dev/tty
  IFS= read -r "$_var" < /dev/tty || return 1
}

resolve_source() {
  # Check if current directory has skills/*/SKILL.md
  for _d in ./skills/*/; do
    if [ -f "${_d}SKILL.md" ]; then
      SRC_DIR="$(pwd)"
      SKILLS_DIR="${SRC_DIR}/skills"
      IS_LOCAL_SRC=1
      return 0
    fi
  done

  # Check script directory if invoked as a file
  case "$0" in
    */*)
      _script_dir="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
      for _d in "$_script_dir"/skills/*/; do
        if [ -f "${_d}SKILL.md" ]; then
          SRC_DIR="$_script_dir"
          SKILLS_DIR="${SRC_DIR}/skills"
          IS_LOCAL_SRC=1
          return 0
        fi
      done
      ;;
  esac

  # Remote download via tarball
  if ! command -v curl >/dev/null 2>&1; then
    err "curl is required to download skills."
    exit 1
  fi
  if ! command -v tar >/dev/null 2>&1; then
    err "tar is required to extract skills."
    exit 1
  fi

  TMP_DIR="$(mktemp -d)"
  log "Downloading latest skills from ${REPO_OWNER}/${REPO_NAME} (${REPO_BRANCH})..."
  curl -fsSL "$TARBALL_URL" -o "${TMP_DIR}/repo.tar.gz"
  tar -xzf "${TMP_DIR}/repo.tar.gz" -C "$TMP_DIR"

  for _d in "${TMP_DIR}/${REPO_NAME}-"*; do
    if [ -d "$_d" ]; then
      SRC_DIR="$_d"
      SKILLS_DIR="${SRC_DIR}/skills"
      break
    fi
  done

  if [ -z "$SKILLS_DIR" ] || [ ! -d "$SKILLS_DIR" ]; then
    err "Failed to locate extracted skills directory."
    exit 1
  fi
}

# Extract frontmatter field (version or deprecated) from SKILL.md
get_frontmatter_value() {
  _file="$1"
  _key="$2"
  [ -f "$_file" ] || return 0
  awk -v key="$_key" '
    NR == 1 && $0 == "---" { in_fm = 1; next }
    in_fm && $0 == "---" { exit }
    in_fm {
      if ($0 ~ "^[[:space:]]*" key ":[[:space:]]*") {
        sub("^[[:space:]]*" key ":[[:space:]]*", "", $0)
        gsub(/^["'\'']|["'\'']$/, "", $0)
        gsub(/[[:space:]]+$/, "", $0)
        print $0
        exit
      }
    }
  ' "$_file"
}

get_skill_version() {
  _ver="$(get_frontmatter_value "$1" "version")"
  if [ -z "$_ver" ]; then
    printf '0.0.0'
  else
    printf '%s' "$_ver"
  fi
}

is_skill_deprecated() {
  _dep="$(get_frontmatter_value "$1" "deprecated")"
  case "$_dep" in
    true|True|TRUE|yes|1) return 0 ;;
    *) return 1 ;;
  esac
}

# List skill names available in SKILLS_DIR
list_repo_skills() {
  for _d in "${SKILLS_DIR}"/*/; do
    [ -f "${_d}SKILL.md" ] || continue
    basename "$_d"
  done | sort
}

# List orphaned pp-* skills in target dir that are no longer in SKILLS_DIR
list_orphaned_skills() {
  _target="$1"
  [ -d "$_target" ] || return 0
  for _d in "${_target}"/pp-*/; do
    [ -d "$_d" ] || continue
    _name="$(basename "$_d")"
    if [ ! -f "${SKILLS_DIR}/${_name}/SKILL.md" ]; then
      printf '%s\n' "$_name"
    fi
  done | sort
}

harness_dir() {
  case "$1" in
    agy)      printf '%s/.gemini/config/skills' "$HOME" ;;
    claude)   printf '%s/.claude/skills' "$HOME" ;;
    codex)    printf '%s/.codex/skills' "$HOME" ;;
    cursor)   printf '%s/.cursor/skills' "$HOME" ;;
    copilot)  printf '%s/.copilot/skills' "$HOME" ;;
    kiro)     printf '%s/.kiro/skills' "$HOME" ;;
    cline)    printf '%s/.cline/skills' "$HOME" ;;
    kimi)     printf '%s/.kimi-code/skills' "$HOME" ;;
    pi|opencode|agents) printf '%s/.agents/skills' "$HOME" ;;
  esac
}

harness_label() {
  case "$1" in
    agy)      printf 'Antigravity (agy)' ;;
    claude)   printf 'Claude Code' ;;
    codex)    printf 'Codex' ;;
    cursor)   printf 'Cursor' ;;
    copilot)  printf 'GitHub Copilot' ;;
    kiro)     printf 'Kiro' ;;
    cline)    printf 'Cline' ;;
    kimi)     printf 'Kimi Code' ;;
    pi)       printf 'Pi' ;;
    opencode) printf 'OpenCode' ;;
    agents)   printf 'Shared (.agents)' ;;
    *)        printf '%s' "$1" ;;
  esac
}

install_one_skill() {
  _skill="$1"
  _target="$2"
  _src="${SKILLS_DIR}/${_skill}"
  _dst="${_target}/${_skill}"

  if [ ! -f "${_src}/SKILL.md" ]; then
    err "Skill not found in repository: ${_skill}"
    return 1
  fi

  mkdir -p "$_target"
  rm -rf "$_dst"

  if [ "$USE_LINK" -eq 1 ] && [ "$IS_LOCAL_SRC" -eq 1 ]; then
    ln -s "$_src" "$_dst"
    log "  [linked] ${_skill} -> ${_dst}"
  else
    mkdir -p "$_dst"
    for _item in "$_src"/* "$_src"/.[!.]* "$_src"/..?*; do
      [ -e "$_item" ] || continue
      _base="$(basename "$_item")"
      [ "$_base" = "README.md" ] && continue
      cp -R "$_item" "${_dst}/${_base}"
    done
    _ver="$(get_skill_version "${_src}/SKILL.md")"
    log "  [installed] ${_skill} (v${_ver}) -> ${_dst}"
  fi
}

ensure_skill_installed() {
  _skill="$1"
  _target="$2"
  _src_md="${SKILLS_DIR}/${_skill}/SKILL.md"
  _dst_md="${_target}/${_skill}/SKILL.md"

  if [ ! -f "$_src_md" ]; then
    err "Skill not found in repository: ${_skill}"
    return 1
  fi

  if [ "$FORCE" -eq 0 ] && [ "$USE_LINK" -eq 0 ] && [ -f "$_dst_md" ]; then
    _lver="$(get_skill_version "$_dst_md")"
    _rver="$(get_skill_version "$_src_md")"
    if [ "$_lver" = "$_rver" ]; then
      log "  [up-to-date] ${_skill} (v${_lver})"
      return 0
    fi
  fi

  install_one_skill "$_skill" "$_target"
}

uninstall_one_skill() {
  _skill="$1"
  _target="$2"
  _dst="${_target}/${_skill}"

  if [ -e "$_dst" ] || [ -L "$_dst" ]; then
    rm -rf "$_dst"
    log "  [removed] ${_skill} from ${_target}"
  else
    log "  [skip] ${_skill} is not installed in ${_target}"
  fi
}

skill_status_text() {
  _skill="$1"
  _target="$2"
  _src_md="${SKILLS_DIR}/${_skill}/SKILL.md"
  _dst_md="${_target}/${_skill}/SKILL.md"

  _remote_ver="$(get_skill_version "$_src_md")"

  if is_skill_deprecated "$_src_md"; then
    if [ -f "$_dst_md" ]; then
      _local_ver="$(get_skill_version "$_dst_md")"
      printf 'deprecated · installed v%s' "$_local_ver"
    else
      printf 'deprecated · not installed'
    fi
    return 0
  fi

  if [ -f "$_dst_md" ]; then
    _local_ver="$(get_skill_version "$_dst_md")"
    if [ "$_local_ver" = "$_remote_ver" ]; then
      printf 'installed v%s · latest' "$_local_ver"
    else
      printf 'update available v%s -> v%s' "$_local_ver" "$_remote_ver"
    fi
  else
    printf 'not installed · v%s' "$_remote_ver"
  fi
}

select_harness_interactive() {
  log ""
  log "Select target harness (space-separated for multiple):"
  log "   1) Antigravity (agy)  ($(harness_dir agy))"
  log "   2) Claude Code        ($(harness_dir claude))"
  log "   3) Codex              ($(harness_dir codex))"
  log "   4) Cursor             ($(harness_dir cursor))"
  log "   5) GitHub Copilot     ($(harness_dir copilot))"
  log "   6) Kiro               ($(harness_dir kiro))"
  log "   7) Cline              ($(harness_dir cline))"
  log "   8) Kimi Code          ($(harness_dir kimi))"
  log "   9) Pi                 ($(harness_dir pi))"
  log "  10) OpenCode           ($(harness_dir opencode))"
  log "  11) Shared (.agents)   ($(harness_dir agents))"
  log "  12) Custom path"
  prompt_read _choices "Choice(s) [1]: " || return 1
  if [ -z "$_choices" ]; then
    _choices="1"
  fi

  HARNESSES=""
  CUSTOM_TARGET=""
  for _c in $_choices; do
    case "$_c" in
      1)  HARNESSES="${HARNESSES} agy" ;;
      2)  HARNESSES="${HARNESSES} claude" ;;
      3)  HARNESSES="${HARNESSES} codex" ;;
      4)  HARNESSES="${HARNESSES} cursor" ;;
      5)  HARNESSES="${HARNESSES} copilot" ;;
      6)  HARNESSES="${HARNESSES} kiro" ;;
      7)  HARNESSES="${HARNESSES} cline" ;;
      8)  HARNESSES="${HARNESSES} kimi" ;;
      9)  HARNESSES="${HARNESSES} pi" ;;
      10) HARNESSES="${HARNESSES} opencode" ;;
      11) HARNESSES="${HARNESSES} agents" ;;
      12)
        prompt_read CUSTOM_TARGET "Enter custom target directory: " || return 1
        ;;
      *)
        err "Invalid selection: $_c"
        ;;
    esac
  done
}

pick_by_index() {
  _idx_target="$1"
  _list="$2"
  _i=0
  for _item in $_list; do
    _i=$((_i + 1))
    if [ "$_i" = "$_idx_target" ]; then
      printf '%s' "$_item"
      return 0
    fi
  done
  return 1
}

interactive_manage_target() {
  _target="$1"
  _label="$2"

  while true; do
    _repo_skills="$(list_repo_skills)"
    _orphaned_skills="$(list_orphaned_skills "$_target")"

    log ""
    log "=================================================="
    log "Target: ${_label} (${_target})"
    log "=================================================="

    _idx=0
    _menu_items=""
    _menu_kinds=""

    for _s in $_repo_skills; do
      _idx=$((_idx + 1))
      _status="$(skill_status_text "$_s" "$_target")"
      printf '  %d) %-16s [%s]\n' "$_idx" "$_s" "$_status"
      _menu_items="${_menu_items} ${_s}"
      _menu_kinds="${_menu_kinds} repo"
    done

    for _s in $_orphaned_skills; do
      _idx=$((_idx + 1))
      _local_ver="$(get_skill_version "${_target}/${_s}/SKILL.md")"
      printf '  %d) %-16s [removed from repo · v%s]\n' "$_idx" "$_s" "$_local_ver"
      _menu_items="${_menu_items} ${_s}"
      _menu_kinds="${_menu_kinds} orphan"
    done

    log ""
    log "Actions: [number(s)] toggle install/update/remove | [a] install/update all"
    log "         [r [num...]] reinstall all or specific | [c] clean deprecated/removed | [u] uninstall all | [q] done"
    prompt_read _act "Select: " || break

    case "$_act" in
      q|Q|"")
        break
        ;;
      a|A)
        for _s in $_repo_skills; do
          if ! is_skill_deprecated "${SKILLS_DIR}/${_s}/SKILL.md"; then
            ensure_skill_installed "$_s" "$_target"
          fi
        done
        ;;
      r|R)
        for _s in $_repo_skills; do
          if ! is_skill_deprecated "${SKILLS_DIR}/${_s}/SKILL.md"; then
            install_one_skill "$_s" "$_target"
          fi
        done
        ;;
      r\ *|R\ *)
        for _num in ${_act#?}; do
          _picked="$(pick_by_index "$_num" "$_menu_items" || true)"
          _picked_kind="$(pick_by_index "$_num" "$_menu_kinds" || true)"
          if [ -z "$_picked" ]; then
            err "Invalid number: $_num"
            continue
          fi
          if [ "$_picked_kind" = "orphan" ]; then
            err "${_picked} is removed from repository and cannot be reinstalled."
            continue
          fi
          install_one_skill "$_picked" "$_target"
        done
        ;;
      c|C)
        _cleaned=0
        for _s in $_repo_skills; do
          if is_skill_deprecated "${SKILLS_DIR}/${_s}/SKILL.md" && [ -d "${_target}/${_s}" ]; then
            uninstall_one_skill "$_s" "$_target"
            _cleaned=1
          fi
        done
        for _s in $_orphaned_skills; do
          uninstall_one_skill "$_s" "$_target"
          _cleaned=1
        done
        if [ "$_cleaned" -eq 0 ]; then
          log "  Nothing to clean."
        fi
        ;;
      u|U)
        for _s in $_repo_skills $_orphaned_skills; do
          if [ -d "${_target}/${_s}" ] || [ -L "${_target}/${_s}" ]; then
            uninstall_one_skill "$_s" "$_target"
          fi
        done
        ;;
      *)
        for _num in $_act; do
          _picked="$(pick_by_index "$_num" "$_menu_items" || true)"
          _picked_kind="$(pick_by_index "$_num" "$_menu_kinds" || true)"

          if [ -z "$_picked" ]; then
            err "Invalid number: $_num"
            continue
          fi

          if [ "$_picked_kind" = "orphan" ]; then
            uninstall_one_skill "$_picked" "$_target"
          else
            _src_md="${SKILLS_DIR}/${_picked}/SKILL.md"
            _dst_md="${_target}/${_picked}/SKILL.md"
            if is_skill_deprecated "$_src_md"; then
              uninstall_one_skill "$_picked" "$_target"
            elif [ -f "$_dst_md" ]; then
              _lver="$(get_skill_version "$_dst_md")"
              _rver="$(get_skill_version "$_src_md")"
              if [ "$_lver" = "$_rver" ]; then
                uninstall_one_skill "$_picked" "$_target"
              else
                install_one_skill "$_picked" "$_target"
              fi
            else
              install_one_skill "$_picked" "$_target"
            fi
          fi
        done
        ;;
    esac
  done
}

# Parse CLI arguments
while [ $# -gt 0 ]; do
  case "$1" in
    --agy)       HARNESSES="${HARNESSES} agy" ;;
    --claude)    HARNESSES="${HARNESSES} claude" ;;
    --codex)     HARNESSES="${HARNESSES} codex" ;;
    --cursor)    HARNESSES="${HARNESSES} cursor" ;;
    --copilot)   HARNESSES="${HARNESSES} copilot" ;;
    --kiro)      HARNESSES="${HARNESSES} kiro" ;;
    --cline)     HARNESSES="${HARNESSES} cline" ;;
    --kimi)      HARNESSES="${HARNESSES} kimi" ;;
    --pi)        HARNESSES="${HARNESSES} pi" ;;
    --opencode)  HARNESSES="${HARNESSES} opencode" ;;
    --agents)    HARNESSES="${HARNESSES} agents" ;;
    --target)
      shift
      [ $# -gt 0 ] || { err "--target requires a directory"; exit 1; }
      CUSTOM_TARGET="$1"
      ;;
    --link)      USE_LINK=1 ;;
    -f|--force)  FORCE=1 ;;
    -a|--all)    ACTION="all" ;;
    --reinstall) ACTION="reinstall"; FORCE=1 ;;
    -u|--uninstall) ACTION="uninstall" ;;
    --clean)     ACTION="clean" ;;
    -h|--help)   usage; exit 0 ;;
    -*)
      err "Unknown option: $1"
      usage
      exit 1
      ;;
    *)
      SELECTED_SKILLS="${SELECTED_SKILLS} $1"
      ;;
  esac
  shift
done

resolve_source

# If skills were explicitly passed without action, action is install
if [ -n "$SELECTED_SKILLS" ] && [ -z "$ACTION" ]; then
  ACTION="install"
fi

# Resolve targets if not provided via flags
if [ -z "$HARNESSES" ] && [ -z "$CUSTOM_TARGET" ]; then
  if has_tty; then
    select_harness_interactive
  else
    err "No target harness specified and no interactive TTY available."
    usage
    exit 1
  fi
fi

# Build list of (label|dir) targets
TARGET_LIST=""
for _h in $HARNESSES; do
  TARGET_LIST="${TARGET_LIST} ${_h}|$(harness_dir "$_h")"
done
if [ -n "$CUSTOM_TARGET" ]; then
  TARGET_LIST="${TARGET_LIST} custom|${CUSTOM_TARGET}"
fi

if [ -z "$TARGET_LIST" ]; then
  err "No target harness selected."
  exit 1
fi

# Execute requested action or interactive menu
if [ -z "$ACTION" ] && has_tty; then
  for _entry in $TARGET_LIST; do
    _h="${_entry%%|*}"
    _dir="${_entry#*|}"
    interactive_manage_target "$_dir" "$(harness_label "$_h")"
  done
  exit 0
fi

# Non-interactive fallback if no action was set (e.g. piped without TTY)
if [ -z "$ACTION" ]; then
  ACTION="all"
fi

for _entry in $TARGET_LIST; do
  _h="${_entry%%|*}"
  _dir="${_entry#*|}"
  log "Target: $(harness_label "$_h") (${_dir})"

  case "$ACTION" in
    all)
      for _s in $(list_repo_skills); do
        if ! is_skill_deprecated "${SKILLS_DIR}/${_s}/SKILL.md"; then
          ensure_skill_installed "$_s" "$_dir"
        fi
      done
      ;;
    reinstall)
      _targets="$SELECTED_SKILLS"
      if [ -z "$_targets" ]; then
        for _s in $(list_repo_skills); do
          if ! is_skill_deprecated "${SKILLS_DIR}/${_s}/SKILL.md"; then
            install_one_skill "$_s" "$_dir"
          fi
        done
      else
        for _s in $_targets; do
          install_one_skill "$_s" "$_dir"
        done
      fi
      ;;
    install)
      for _s in $SELECTED_SKILLS; do
        ensure_skill_installed "$_s" "$_dir"
      done
      ;;
    uninstall)
      _targets="$SELECTED_SKILLS"
      if [ -z "$_targets" ]; then
        _targets="$(list_repo_skills) $(list_orphaned_skills "$_dir")"
      fi
      for _s in $_targets; do
        uninstall_one_skill "$_s" "$_dir"
      done
      ;;
    clean)
      _cleaned=0
      for _s in $(list_repo_skills); do
        if is_skill_deprecated "${SKILLS_DIR}/${_s}/SKILL.md" && [ -d "${_dir}/${_s}" ]; then
          uninstall_one_skill "$_s" "$_dir"
          _cleaned=1
        fi
      done
      for _s in $(list_orphaned_skills "$_dir"); do
        uninstall_one_skill "$_s" "$_dir"
        _cleaned=1
      done
      if [ "$_cleaned" -eq 0 ]; then
        log "  Nothing to clean."
      fi
      ;;
  esac
done
