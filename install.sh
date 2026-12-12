#!/usr/bin/env bash
# Flutter AI Kit — installer / updater
#
#   ./install.sh /path/to/project            # first install (never overwrites existing files)
#   ./install.sh /path/to/project --update   # refresh kit-owned files, keep project-owned files
#
# Kit-owned (replaced on --update):   .ai/{README.md,RULES.md,WORKFLOW.md,KIT_VERSION}
#                                     .ai/{standards,templates,checklists,prompts}/  .claude/commands/<kit commands>
#                                     .ai/.kit-commands (manifest; --update removes kit commands the kit no longer ships)
#                                     .ai/KIT_CHANGELOG.md  .ai/templates/PROJECT.template.md (read by /upgrade-kit)
# Upgrade marker (--update only):     .ai/.kit-upgrade-from = the kit version before the first unprocessed update;
#                                     /upgrade-kit reads it and deletes it when done.
# Project-owned (never overwritten):  .ai/PROJECT.md  .ai/decisions/  CHANGELOG.md
# AGENTS.md / CLAUDE.md:              only the block between <!-- ai-kit:start --> and <!-- ai-kit:end --> is managed;
#                                     everything else in those files (your own notes) is preserved.
set -euo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/kit" && pwd)"
TARGET="${1:-}"
MODE="${2:-install}"

usage() {
  cat >&2 <<USAGE
Usage: $0 /path/to/flutter-project [--update]
  Kit-owned directories (.ai/standards, .ai/templates, .ai/checklists, .ai/prompts) belong to the kit:
  --update replaces them wholesale, including any files you added inside them. Keep your own
  files in .ai/PROJECT.md, .ai/decisions/ or outside those directories.
USAGE
}

if [[ -z "$TARGET" || ! -d "$TARGET" ]]; then
  usage
  exit 1
fi
if [[ "$MODE" != "install" && "$MODE" != "--update" ]]; then
  echo "Unknown argument: $MODE" >&2
  usage
  exit 2
fi
TARGET="$(cd "$TARGET" && pwd)"

if [[ ! -f "$TARGET/pubspec.yaml" ]] || ! grep -Eq 'sdk:[[:space:]]*flutter' "$TARGET/pubspec.yaml"; then
  echo "⚠  $TARGET has no pubspec.yaml containing 'sdk: flutter' — is this a Flutter project? Continuing anyway."
fi

UPDATE=false
[[ "$MODE" == "--update" ]] && UPDATE=true

log() { printf '  %-10s %s\n' "$1" "$2"; }

copy_kit_owned() { # $1 = relative path (file or dir)
  local src="$KIT_DIR/$1" dst="$TARGET/$1"
  if [[ ! -e "$src" ]]; then
    echo "Kit source missing: $src" >&2
    exit 1
  fi
  if [[ -e "$dst" && "$UPDATE" == false ]]; then
    log "skip" "$1 (exists — use --update to refresh)"
    return
  fi
  mkdir -p "$(dirname "$dst")"
  if [[ -d "$src" ]]; then
    local tmpd="$dst.kit-new"
    rm -rf "$tmpd"
    cp -R "$src" "$tmpd" || { rm -rf "$tmpd"; echo "Copy failed: $1" >&2; exit 1; }
    if [[ -e "$dst" && "$UPDATE" == true ]]; then
      log "replace" "$1 (kit-owned directory: files you added inside are replaced)"
    fi
    rm -rf "$dst"
    mv "$tmpd" "$dst"
  else
    cp "$src" "$dst"
  fi
  log "$([[ "$UPDATE" == true ]] && echo updated || echo added)" "$1"
}

copy_project_owned() { # never overwrite
  local src="$KIT_DIR/$1" dst="$TARGET/$1"
  if [[ -e "$dst" ]]; then
    log "keep" "$1 (project-owned)"
    return
  fi
  mkdir -p "$(dirname "$dst")"
  cp -R "$src" "$dst"
  log "added" "$1"
}

merge_entry_file() { # AGENTS.md / CLAUDE.md
  local name="$1" src="$KIT_DIR/$1" dst="$TARGET/$1"
  if [[ ! -f "$dst" ]]; then
    cp "$src" "$dst"
    log "added" "$name"
    return
  fi
  local block
  if [[ ! -f "$src" ]]; then echo "Kit source missing: $src" >&2; exit 1; fi
  block="$(awk '/<!-- ai-kit:start/{f=1} f{print} /<!-- ai-kit:end -->/{f=0}' "$src")"
  if grep -q '<!-- ai-kit:start' "$dst"; then
    if [[ "$UPDATE" == false ]]; then
      log "skip" "$name (kit block already present)"
      return
    fi
    local starts ends s_line e_line
    starts="$(grep -c '<!-- ai-kit:start' "$dst" || true)"
    ends="$(grep -c '<!-- ai-kit:end -->' "$dst" || true)"
    s_line="$(grep -n '<!-- ai-kit:start' "$dst" | head -1 | cut -d: -f1 || true)"
    e_line="$(grep -n '<!-- ai-kit:end -->' "$dst" | head -1 | cut -d: -f1 || true)"
    if [[ "$starts" != 1 || "$ends" != 1 || "${s_line:-0}" -ge "${e_line:-0}" ]]; then
      log "WARN" "$name has malformed ai-kit markers (start=$starts end=$ends) — left untouched; fix by hand"
      return
    fi
    local tmp; tmp="$(mktemp)"
    if ! BLOCK="$block" awk '
      /<!-- ai-kit:start/ { print ENVIRON["BLOCK"]; skip=1; next }
      /<!-- ai-kit:end -->/ { skip=0; next }
      !skip { print }
    ' "$dst" > "$tmp"; then rm -f "$tmp"; echo "Merge failed: $name" >&2; exit 1; fi
    cat "$tmp" > "$dst"
    rm -f "$tmp"
    log "updated" "$name (kit block only)"
  else
    printf '\n%s\n' "$block" >> "$dst"
    log "appended" "$name (existing content preserved)"
  fi
}

semver_gt() { # true (0) when $1 > $2 (x.y.z numeric comparison)
  local IFS=.
  local -a a=($1) b=($2)
  local i ai bi
  for i in 0 1 2; do
    ai="${a[$i]:-0}"; bi="${b[$i]:-0}"
    [[ "$ai" =~ ^[0-9]+$ && "$bi" =~ ^[0-9]+$ ]] || return 1
    if (( 10#$ai > 10#$bi )); then return 0; fi
    if (( 10#$ai < 10#$bi )); then return 1; fi
  done
  return 1
}

NEW_KIT_VERSION="$(tr -d '[:space:]' < "$KIT_DIR/.ai/KIT_VERSION")"
OLD_KIT_VERSION=""
if [[ -f "$TARGET/.ai/KIT_VERSION" ]]; then
  OLD_KIT_VERSION="$(tr -d '[:space:]' < "$TARGET/.ai/KIT_VERSION")"
fi

echo "Flutter AI Kit v$NEW_KIT_VERSION → $TARGET ($([[ "$UPDATE" == true ]] && echo update || echo install))"

DOWNGRADE=false
if [[ "$UPDATE" == true && -n "$OLD_KIT_VERSION" ]] && semver_gt "$OLD_KIT_VERSION" "$NEW_KIT_VERSION"; then
  DOWNGRADE=true
  log "WARN" "installed kit v$OLD_KIT_VERSION is newer than source v$NEW_KIT_VERSION — downgrade; skipping .ai/.kit-upgrade-from"
fi

# Marker first (R: written right after capturing the old version): keeps the OLDEST unprocessed version.
MARKER="$TARGET/.ai/.kit-upgrade-from"
if [[ "$UPDATE" == true && "$DOWNGRADE" == false && -n "$OLD_KIT_VERSION" && "$OLD_KIT_VERSION" != "$NEW_KIT_VERSION" && ! -f "$MARKER" ]]; then
  printf '%s\n' "$OLD_KIT_VERSION" > "$MARKER"
  log "added" ".ai/.kit-upgrade-from ($OLD_KIT_VERSION)"
fi

KIT_OWNED_PATHS=(.ai/README.md .ai/RULES.md .ai/WORKFLOW.md .ai/KIT_VERSION
                 .ai/standards .ai/templates .ai/checklists .ai/prompts)
for path in "${KIT_OWNED_PATHS[@]}"; do
  copy_kit_owned "$path"
done

copy_kit_file() { # $1 = absolute source file, $2 = relative destination
  local src="$1" dst="$TARGET/$2"
  if [[ -e "$dst" && "$UPDATE" == false ]]; then
    log "skip" "$2 (exists — use --update to refresh)"
    return
  fi
  mkdir -p "$(dirname "$dst")"
  cp "$src" "$dst"
  log "$([[ "$UPDATE" == true ]] && echo updated || echo added)" "$2"
}

# What changed between kit versions, and the current PROJECT.md layout: both read by /upgrade-kit.
copy_kit_file "$KIT_DIR/../KIT_CHANGELOG.md" .ai/KIT_CHANGELOG.md
copy_kit_file "$KIT_DIR/.ai/PROJECT.md" .ai/templates/PROJECT.template.md

KIT_CMDS=()
for cmd in "$KIT_DIR"/.claude/commands/*.md; do
  base="$(basename "$cmd")"
  # Only commands the kit actually installs are recorded; a project's pre-existing same-named command is not.
  if [[ "$UPDATE" == true || ! -e "$TARGET/.claude/commands/$base" ]]; then
    KIT_CMDS+=("$base")
  fi
  copy_kit_owned ".claude/commands/$base"
done

# Kit command manifest: lets --update remove commands the kit no longer ships,
# without touching the project's own commands in .claude/commands/.
MANIFEST="$TARGET/.ai/.kit-commands"
if [[ "$UPDATE" == true && -f "$MANIFEST" ]]; then
  while IFS= read -r old || [[ -n "$old" ]]; do
    old="${old%$'\r'}"
    [[ -z "$old" || "$old" == */* ]] && continue
    if [[ ! -f "$KIT_DIR/.claude/commands/$old" && -f "$TARGET/.claude/commands/$old" ]]; then
      rm -f "$TARGET/.claude/commands/$old"
      log "removed" ".claude/commands/$old (no longer in kit)"
    fi
  done < "$MANIFEST"
fi
if [[ "$UPDATE" == true || ! -f "$MANIFEST" ]]; then
  mkdir -p "$(dirname "$MANIFEST")"
  printf '%s\n' ${KIT_CMDS[@]+"${KIT_CMDS[@]}"} > "$MANIFEST"
fi

copy_project_owned .ai/PROJECT.md
copy_project_owned .ai/decisions

# System changelog baseline — created only if the project has none.
if [[ ! -e "$TARGET/CHANGELOG.md" ]]; then
  sed "s/YYYY-MM-DD/$(date +%Y-%m-%d)/" "$KIT_DIR/CHANGELOG.md" > "$TARGET/CHANGELOG.md"
  log "added" "CHANGELOG.md"
else
  log "keep" "CHANGELOG.md (project-owned)"
fi

merge_entry_file AGENTS.md
merge_entry_file CLAUDE.md

if [[ "$UPDATE" == true ]]; then
  if [[ "$DOWNGRADE" == true ]]; then
    echo
    echo "WARN: Kit files replaced with older version v$NEW_KIT_VERSION (was v$OLD_KIT_VERSION). .ai/.kit-upgrade-from was not written."
  elif [[ -f "$MARKER" ]]; then
    cat <<EOF

Kit updated: v$(tr -d '[:space:]' < "$MARKER") → v$NEW_KIT_VERSION. No project code was changed.
Next steps:
  1. Review and commit:  git diff --stat && git add -A && git commit -m "chore: update AI kit to $NEW_KIT_VERSION"
  2. Run /upgrade-kit (other tools: paste .ai/prompts/10-upgrade-kit.md) to see what the new kit
     version asks of this project and apply only the items you approve.
EOF
  else
    echo
    echo "Kit files refreshed (v$NEW_KIT_VERSION, no version change). No project code was changed."
  fi
  exit 0
fi

cat <<'EOF'

Next steps:
  0. If the project is not a git repository yet: git init && git add -A && git commit -m "chore: flutter create + AI kit"
     (setup, api-sync and upgrade-kit rely on git to show and restore changes).
  1. Open the project with your AI tool (Claude Code commands; other tools: paste .ai/prompts/*.md):
       new project       → /setup-project "<project name>"   (.ai/prompts/08-setup-project.md)
       existing project  → /reconcile-kit (09), then /analyze (01)   (or /setup-project if it is still empty)
  2. Review the proposed values and complete .ai/PROJECT.md (sections marked [YOU]).
  3. Kit-owned directories (.ai/standards, templates, checklists, prompts) belong to the kit and are replaced
     by --update; keep your own material in .ai/PROJECT.md, .ai/decisions/ or elsewhere.
  4. Commit .ai/, .claude/commands/, AGENTS.md, CLAUDE.md and CHANGELOG.md.
EOF
