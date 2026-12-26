#!/bin/bash
# Shared shell helpers for Python wheel build recipes.

# Split shell-style quoted arguments without losing spaces inside quotes.
_wheel_split_args() {
    python3 -c 'import shlex, sys; args = shlex.split(sys.argv[1]); sys.stdout.write("\n".join(args) + ("\n" if args else ""))' "$1"
}

# Normalize per-wheel build settings into -C<setting> arguments understood by
# both pip and python -m build. WHEELS_BUILD_ARGS may use modern
# -C/--config-settings options or legacy setup.py-style tokens, which are mapped
# to setuptools' --global-option config setting. The second argument is the raw
# WHEELS_CONFIG_SETTINGS list.
wheel_config_args() {
    local raw_build_args=${1:-}
    local raw_config_settings=${2:-}
    local -a args=()
    local -a tokens=()
    local token setting i

    mapfile -t tokens < <(_wheel_split_args "$raw_build_args")
    i=0
    while (( i < ${#tokens[@]} )); do
        token=${tokens[$i]}
        case "$token" in
            -C|--config-setting|--config-settings)
                i=$((i + 1))
                if (( i >= ${#tokens[@]} )); then
                    echo "ERROR: missing value for $token in WHEELS_BUILD_ARGS" >&2
                    return 2
                fi
                setting=${tokens[$i]}
                case "$setting" in
                    -C*) args+=("$setting") ;;
                    --config-setting=*|--config-settings=*) args+=("-C${setting#*=}") ;;
                    *) args+=("-C${setting}") ;;
                esac
                ;;
            -C*) args+=("$token") ;;
            --config-setting=*|--config-settings=*) args+=("-C${token#*=}") ;;
            *) args+=("-C--global-option=${token}") ;;
        esac
        i=$((i + 1))
    done

    tokens=()
    mapfile -t tokens < <(_wheel_split_args "$raw_config_settings")
    for token in "${tokens[@]}"; do
        case "$token" in
            -C*) args+=("$token") ;;
            --config-setting=*|--config-settings=*) args+=("-C${token#*=}") ;;
            *) args+=("-C${token}") ;;
        esac
    done

    if (( ${#args[@]} )); then
        printf '%s\n' "${args[@]}"
    fi
}

# Find a downloaded sdist, accepting normal, hyphenated or underscored wheel names.
# Sets WHEEL_SDIST to the path, or empty when not found.
wheel_find_sdist() {
    local name=$1
    local version=$2
    local distrib_dir=$3
    local -a names=("$name")
    local alt ext

    if [ "$name" != "${name//_/-}" ]; then
        names+=("${name//_/-}")
    fi
    if [ "$name" != "${name//-/_}" ]; then
        names+=("${name//-/_}")
    fi
    WHEEL_SDIST=""
    for alt in "${names[@]}"; do
        for ext in tar.gz tar.xz zip; do
            if [ -f "$distrib_dir/${alt}-${version}.${ext}" ]; then
                WHEEL_SDIST="$distrib_dir/${alt}-${version}.${ext}"
                return 0
            fi
        done
    done
}

# Inspect an sdist/source tree and set WHEEL_KIND and WHEEL_AUTO_REQS.
wheel_detect_backend() {
    local script=$1
    local source=$2
    local profile

    WHEEL_KIND=unknown
    WHEEL_AUTO_REQS=()
    [ -n "$source" ] || return 0
    profile=$(python3 "$script" "$source" 2>/dev/null || echo "unknown unknown")
    read -r WHEEL_KIND _ <<< "$profile"
    mapfile -t WHEEL_AUTO_REQS < <(printf '%s\n' "$profile" | sed -n 's/^requires //p')
}

wheel_report_backend() {
    echo "===>  Detected wheel build backend: [$WHEEL_KIND]"
    if (( ${#WHEEL_AUTO_REQS[@]} > 0 )); then
        echo "===>  Detected wheel build requirements: [${WHEEL_AUTO_REQS[*]}]"
    fi
}

# Filter detected requirements down to distributions not already installed in
# the given Python environment. Sets WHEEL_MISSING_REQS.
wheel_missing_reqs() {
    local python_bin=$1
    shift

    WHEEL_MISSING_REQS=()
    [ $# -gt 0 ] || return 0
    mapfile -t WHEEL_MISSING_REQS < <("$python_bin" - "$@" <<'PY'
import importlib.metadata
import re
import sys

installed = {
    re.sub(r"[-_.]+", "-", dist.metadata["Name"] or "").lower()
    for dist in importlib.metadata.distributions()
}
for requirement in sys.argv[1:]:
    match = re.match(r"\s*([A-Za-z0-9][A-Za-z0-9._-]*)", requirement)
    if not match:
        continue
    name = re.sub(r"[-_.]+", "-", match.group(1)).lower()
    if name not in installed:
        print(requirement)
PY
)
}

# Validate WHEELS_BUILD_FRONTEND and fall back to pip when the build frontend
# cannot be used. Sets WHEEL_FRONTEND.
wheel_select_frontend() {
    local configured=$1
    local python_bin=$2
    local wheel_url=${3:-}

    case "$configured" in
        pip|build) ;;
        *)
            echo "ERROR: invalid WHEELS_BUILD_FRONTEND=$configured (expected pip or build)" >&2
            return 2
            ;;
    esac
    WHEEL_FRONTEND=$configured
    if [ "$WHEEL_FRONTEND" = build ]; then
        if [ -n "$wheel_url" ]; then
            echo "===>  WHEEL_URL set; using pip frontend instead of build"
            WHEEL_FRONTEND=pip
        elif ! "$python_bin" -c 'import build' >/dev/null 2>&1; then
            echo "===>  python build module unavailable in crossenv; using pip frontend"
            WHEEL_FRONTEND=pip
        fi
    fi
}

# Unpack the sdist for the build frontend when no prepared source directory was
# supplied. Sets WHEEL_SOURCE_DIR.
wheel_prepare_source() {
    local work_dir=$1
    local patch_script=$2
    local name=$3
    local version=$4

    WHEEL_SOURCE_DIR=$5
    if [ "$WHEEL_FRONTEND" = build ] && [ -z "$WHEEL_SOURCE_DIR" ]; then
        if [ -z "$WHEEL_SDIST" ]; then
            echo "ERROR: no local sdist for ${name}-${version} with build frontend" >&2
            return 2
        fi
        WHEEL_SOURCE_DIR="$work_dir/wheel-src/${name}-${version}"
        sh "$patch_script" "$WHEEL_SDIST" "$WHEEL_SOURCE_DIR" || return 1
    fi
}
