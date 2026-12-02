#!/usr/bin/env bash
# shellcheck disable=SC2088 # "~/" in messages is display text, not a path
# Installs the extensions listed in vscode/extensions.txt, plus the local C
# comment extension (vscode/comment-continuation), into every editor it finds:
# Microsoft VS Code (`code`) and VSCodium (`codium`).  Works on macOS,
# Debian 13, and Raspberry Pi OS.  Safe to rerun: installed extensions are
# skipped.  Settings and keybindings are still merged by hand (docs/vscode.md).
set -euo pipefail
# shellcheck source=scripts/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

usage() {
	cat <<EOF
Usage: $(basename "$0") [--editor code|codium] [--cli PATH] [--dry-run]

  --editor code|codium  only this editor (default: every one found)
  --cli PATH            use this editor command, e.g. a VSCodium AppImage.
                        It counts as VSCodium if its name contains "codium".
  --dry-run             show what would be installed; change nothing
EOF
}

LIST="$REPO_DIR/vscode/extensions.txt"
LOCAL_EXT_SRC="$REPO_DIR/vscode/comment-continuation"
LOCAL_EXT_ID='emilio-local.c-comment-continuation'

ONLY_EDITOR=''
CLI=''
DRY_RUN=0
while [ $# -gt 0 ]; do
	case $1 in
	--editor)
		[ $# -ge 2 ] || die '--editor needs code or codium'
		case $2 in code | codium) ONLY_EDITOR=$2 ;; *) die "--editor must be code or codium, not '$2'" ;; esac
		shift
		;;
	--cli)
		[ $# -ge 2 ] || die '--cli needs a path'
		CLI=$2
		shift
		;;
	--dry-run) DRY_RUN=1 ;;
	-h | --help)
		usage
		exit 0
		;;
	*)
		usage >&2
		die "unknown option: $1"
		;;
	esac
	shift
done

refuse_root
[ -r "$LIST" ] || die "missing $LIST"

# Prints the command for editor kind $1 (code or codium): PATH first, then
# the macOS app bundles, whose command-line tool isn't on PATH by default.
find_cli() {
	local name app dir
	case $1 in
	code) name=code app='Visual Studio Code.app' ;;
	codium) name=codium app='VSCodium.app' ;;
	esac
	if command -v "$name" >/dev/null 2>&1; then
		command -v "$name"
		return 0
	fi
	for dir in /Applications "$HOME/Applications"; do
		if [ -x "$dir/$app/Contents/Resources/app/bin/$name" ]; then
			printf '%s\n' "$dir/$app/Contents/Resources/app/bin/$name"
			return 0
		fi
	done
	return 1
}

editor_label() {
	case $1 in code) printf 'VS Code' ;; codium) printf 'VSCodium' ;; esac
}

install_hint() {
	if [ "$(uname -s)" = Darwin ]; then
		printf '%s\n' 'brew install --cask visual-studio-code   (or: vscodium)'
	elif [ -e /etc/rpi-issue ]; then
		printf '%s\n' 'sudo apt install code   (Raspberry Pi OS packages VS Code)'
	else
		printf '%s\n' 'VS Code: the .deb from https://code.visualstudio.com/download; VSCodium: its apt repo at https://vscodium.com'
	fi
}

FAILED=''

# Installs the listed extensions for editor kind $1 through command $2.
install_listed() {
	local kind=$1 cli=$2 installed line id only rest lid
	installed=$("$cli" --list-extensions </dev/null 2>/dev/null | tr '[:upper:]' '[:lower:]') ||
		die "'$cli --list-extensions' failed"
	while IFS= read -r line || [ -n "$line" ]; do
		line=${line%%#*}
		read -r id only rest <<<"$line" || true
		[ -n "$id" ] || continue
		case $only in '' | code | codium) ;; *)
			warn "extensions.txt: '$only' after $id is not code or codium; skipped"
			continue
			;;
		esac
		[ -n "$rest" ] && warn "extensions.txt: ignoring '$rest' after $id"
		if [ -n "$only" ] && [ "$only" != "$kind" ]; then
			continue
		fi
		lid=$(printf '%s' "$id" | tr '[:upper:]' '[:lower:]')
		case $'\n'"$installed"$'\n' in
		*$'\n'"$lid"$'\n'*)
			printf '  ok       %s\n' "$id"
			continue
			;;
		esac
		if [ "$DRY_RUN" -eq 1 ]; then
			printf '  install  %s (dry run)\n' "$id"
		elif "$cli" --install-extension "$id" </dev/null >/dev/null 2>&1; then
			printf '  added    %s\n' "$id"
		else
			printf '  FAILED   %s\n' "$id"
			FAILED="$FAILED $(editor_label "$kind"):$id"
		fi
	done <"$LIST"
}

# Packs vscode/comment-continuation into a .vsix (a zip with a manifest, as
# vsce would make) at $1, so the editor installs and registers it like any
# other extension.
build_local_vsix() {
	command -v python3 >/dev/null 2>&1 || die 'python3 is needed to pack the local extension'
	python3 -I - "$LOCAL_EXT_SRC" "$1" <<'PY'
import json, os, sys, zipfile
from xml.sax.saxutils import escape, quoteattr

src, out = sys.argv[1], sys.argv[2]
with open(os.path.join(src, "package.json"), encoding="utf-8") as f:
    pkg = json.load(f)
def prop(key, value):
    return "<Property Id=%s Value=%s/>" % (quoteattr("Microsoft.VisualStudio.Code." + key), quoteattr(value))
manifest = (
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011">\n'
    "<Metadata><Identity Language=\"en-US\" Id=%s Version=%s Publisher=%s/>"
    "<DisplayName>%s</DisplayName><Description xml:space=\"preserve\">%s</Description>"
    "<Categories>%s</Categories><Properties>%s%s</Properties></Metadata>\n"
    '<Installation><InstallationTarget Id="Microsoft.VisualStudio.Code"/></Installation><Dependencies/>'
    '<Assets><Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true"/></Assets>\n'
    "</PackageManifest>\n"
) % (
    quoteattr(pkg["name"]), quoteattr(pkg["version"]), quoteattr(pkg["publisher"]),
    escape(pkg.get("displayName", pkg["name"])), escape(pkg.get("description", "")),
    escape(",".join(pkg.get("categories", []))),
    prop("Engine", pkg["engines"]["vscode"]), prop("ExecutesCode", "false"),
)
types = (
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension=".json" ContentType="application/json"/>'
    '<Default Extension=".md" ContentType="text/markdown"/>'
    '<Default Extension=".vsixmanifest" ContentType="text/xml"/></Types>\n'
)
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    z.writestr("[Content_Types].xml", types)
    z.writestr("extension.vsixmanifest", manifest)
    for name in sorted(os.listdir(src)):
        path = os.path.join(src, name)
        if os.path.isfile(path) and not name.startswith("."):
            z.write(path, "extension/" + name)
PY
}

# Installs the local comment extension into editor command $2, replacing the
# installed copy so it always matches the repo.
install_local() {
	local kind=$1 cli=$2
	if [ "$DRY_RUN" -eq 1 ]; then
		printf '  install  %s (local, dry run)\n' "$LOCAL_EXT_ID"
		return 0
	fi
	if "$cli" --install-extension "$LOCAL_VSIX" --force </dev/null >/dev/null 2>&1; then
		printf '  updated  %s (local)\n' "$LOCAL_EXT_ID"
	else
		printf '  FAILED   %s (local)\n' "$LOCAL_EXT_ID"
		FAILED="$FAILED $(editor_label "$kind"):$LOCAL_EXT_ID"
	fi
}

# The editors to install into, as "kind<TAB>command" lines.
TARGETS=''
if [ -n "$CLI" ]; then
	if [ ! -x "$CLI" ]; then
		found=$(command -v "$CLI" 2>/dev/null) || die "--cli: '$CLI' is not an executable"
		CLI=$found
	fi
	case $(basename "$CLI") in *codium*) kind=codium ;; *) kind=code ;; esac
	[ -z "$ONLY_EDITOR" ] || [ "$ONLY_EDITOR" = "$kind" ] || die "--cli is $(editor_label "$kind"), not $(editor_label "$ONLY_EDITOR")"
	TARGETS="$kind	$CLI"
else
	for kind in code codium; do
		[ -z "$ONLY_EDITOR" ] || [ "$ONLY_EDITOR" = "$kind" ] || continue
		if cli=$(find_cli "$kind"); then
			TARGETS="$TARGETS$kind	$cli"$'\n'
		fi
	done
fi
[ -n "$TARGETS" ] || die "no ${ONLY_EDITOR:+$(editor_label "$ONLY_EDITOR") }editor found.  Install one: $(install_hint)"

if [ "$DRY_RUN" -eq 0 ]; then
	TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/vscode-ext.XXXXXX")
	trap 'rm -rf "$TMP_DIR"' EXIT
	LOCAL_VSIX="$TMP_DIR/$LOCAL_EXT_ID.vsix"
	build_local_vsix "$LOCAL_VSIX"
fi

while IFS='	' read -r kind cli; do
	[ -n "$kind" ] || continue
	info "$(editor_label "$kind"): $cli"
	install_listed "$kind" "$cli"
	install_local "$kind" "$cli"
done <<<"$TARGETS"

if [ -n "$FAILED" ]; then
	warn "not installed:$FAILED"
	warn 'VSCodium installs from Open VSX, which lacks some Microsoft extensions.  Rerun to retry after a network error.'
	exit 1
fi
if [ "$DRY_RUN" -eq 0 ]; then
	info 'done.  Run "Developer: Reload Window" in any open editor window.'
fi
