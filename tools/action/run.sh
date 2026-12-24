#!/usr/bin/env bash
# run.sh: the run step of fvet's GitHub Action (action.yml), in the
# working directory.
#
# Runs `fvet COMMAND ARGS [fail-level options] [--reporter=R --output-to=F]
# PATHS`, then for an analysis command (analyze, calculate-metrics, check-*,
# run) the extra reports asked for, each one more run that fvet's cache makes
# nearly free: the issues as workflow commands (--reporter=github, which
# GitHub turns into annotations) and a SARIF report. For the code scanning
# upload, a copy of the SARIF report gets URIs relative to the repository
# (GitHub reads them so) when fvet's root folder is a subfolder, and run's
# per-command categories under the upload's category (sarif_relative.py).
#
# Always exits 0 unless an input is wrong, so that the cache is saved and
# the report uploaded; the outputs say what happened: exit-code, fail (true
# when the action must fail: an error, or fatal issues unless fail-level is
# none), report, sarif, upload (the copy to upload) and category.
#
# Inputs come as FVET_* variables (see action.yml); FVET is the executable.
# ARGS, PATHS and COMMAND are split as shell words (quotes group words,
# backslashes escape), with nothing expanded. Works with bash 3.2.
set -uo pipefail

fvet=${FVET:-fvet}

output() { echo "$1=$2" >>"${GITHUB_OUTPUT:-/dev/null}"; }

usage() {
  echo "::error title=fvet::$1"
  exit 1
}

# words TEXT: TEXT's shell words, each ended by a NUL.
words() {
  if [[ -n ${1//[[:space:]]/} ]]; then
    printf '%s' "$1" | xargs printf '%s\0'
  fi
}

cmd=()
while IFS= read -r -d '' w; do cmd+=("$w"); done < <(words "${FVET_COMMAND:-analyze}")
args=()
while IFS= read -r -d '' w; do args+=("$w"); done < <(words "${FVET_ARGS:-}")
paths=()
while IFS= read -r -d '' w; do paths+=("$w"); done < <(words "${FVET_PATHS:-.}")
[[ ${#cmd[@]} -gt 0 ]] || usage "the command input is empty"
first=${cmd[0]}

analysis=false
case $first in
analyze | calculate-metrics | check-* | run) analysis=true ;;
esac

# The fail level as the command's options.
level=${FVET_FAIL_LEVEL:-}
fatal=()
case $level in
'' | none) ;;
*)
  case $first:$level in
  analyze:error) fatal=(--no-fatal-warnings) ;;
  analyze:warning) fatal=(--fatal-warnings) ;;
  analyze:style) fatal=(--fatal-style) ;;
  calculate-metrics:near | calculate-metrics:high | calculate-metrics:very-high) fatal=(--fatal-level="$level") ;;
  run:error | run:warning | run:style) fatal=(--fatal-level="$level") ;;
  *) usage "fail-level $level does not apply to $first (see the action's fail-level input)" ;;
  esac
  ;;
esac

# The main report.
reporter=${FVET_REPORTER:-console}
report=
report_opts=()
if $analysis; then
  case $reporter in
  console | github) report_opts=(--reporter="$reporter") ;;
  html)
    report=${FVET_OUTPUT:-fvet-report}
    report_opts=(--reporter=html --output-dir="$report")
    ;;
  json | codeclimate | gitlab | sonar | sarif | junit | checkstyle)
    case $reporter in
    sarif) ext=sarif ;;
    junit | checkstyle) ext=xml ;;
    *) ext=json ;;
    esac
    report=${FVET_OUTPUT:-fvet-report.$ext}
    mkdir -p "$(dirname "$report")"
    report_opts=(--reporter="$reporter" --output-to="$report")
    ;;
  *) usage "unknown reporter $reporter" ;;
  esac
elif [[ $reporter != console ]]; then
  usage "the reporter input applies to analyze, calculate-metrics, the check-* commands and run, not $first"
fi

# absolute PATH: PATH made absolute.
absolute() {
  case $1 in
  /*) printf '%s' "$1" ;;
  *) printf '%s/%s' "$(pwd)" "${1#./}" ;;
  esac
}

# aux REPORTER [OPTIONS]: one more run for an extra report; its console
# output is dropped, and what it printed on stderr is shown when it failed,
# else only the warning of a SARIF report's cut, as a warning annotation
# (the main run prints the others).
aux() {
  local err code reporter=$1
  shift
  err=$(mktemp)
  "$fvet" "${cmd[@]}" ${args[@]+"${args[@]}"} --reporter="$reporter" "$@" ${paths[@]+"${paths[@]}"} 2>"$err" >"${aux_stdout:-/dev/null}"
  code=$?
  if [[ $code != 0 && $code != 2 ]]; then
    echo "::warning title=fvet::the --reporter=$reporter run exited with $code"
    cat "$err" >&2
  else
    while IFS= read -r line; do
      case $line in
      "fvet: the SARIF report "*) echo "::warning title=fvet::${line#fvet: }" ;;
      esac
    done <"$err"
  fi
  rm -f "$err"
}

main=(fvet "${cmd[@]}" ${args[@]+"${args[@]}"} ${fatal[@]+"${fatal[@]}"} ${report_opts[@]+"${report_opts[@]}"} ${paths[@]+"${paths[@]}"})
printf '%q ' "${main[@]}"
echo
"$fvet" "${main[@]:1}"
code=$?
output exit-code "$code"
if [[ -n $report ]]; then
  output report "$(absolute "$report")"
fi

if $analysis && [[ ${FVET_ANNOTATIONS:-true} == true && $reporter != github ]]; then
  aux_stdout=/dev/stdout aux github
fi

sarif=
if $analysis && [[ ${FVET_UPLOAD_SARIF:-false} == true || -n ${FVET_SARIF_FILE:-} ]]; then
  if [[ $reporter == sarif ]]; then
    sarif=$report
  else
    sarif=${FVET_SARIF_FILE:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/fvet-$$.sarif}
    mkdir -p "$(dirname "$sarif")"
    aux sarif --output-to="$sarif"
  fi
  if [[ -f $sarif ]]; then
    sarif=$(absolute "$sarif")
    output sarif "$sarif"
  else
    echo "::warning title=fvet::no SARIF report was written"
    sarif=
  fi
fi

if [[ -n $sarif && ${FVET_UPLOAD_SARIF:-false} == true ]]; then
  category=${FVET_CATEGORY:-}
  if [[ -z $category ]]; then
    dir=${FVET_WORKING_DIRECTORY:-.}
    dir=${dir#./}
    dir=${dir%/}
    category=fvet/${cmd[*]}
    category=${category// /-}
    if [[ -n $dir && $dir != . ]]; then
      category=$category/$dir
    fi
  fi
  output category "$category"
  upload=${RUNNER_TEMP:-${TMPDIR:-/tmp}}/fvet-upload-$$.sarif
  workspace=${GITHUB_WORKSPACE:-$(pwd)}
  if command -v python3 >/dev/null; then
    python3 -I "$(dirname "$0")/sarif_relative.py" "$sarif" "$upload" "$workspace" "$category" || upload=$sarif
  else
    echo "::warning title=fvet::python3 is not installed: the SARIF report is uploaded with URIs relative to fvet's root folder"
    upload=$sarif
  fi
  output upload "$upload"
fi

fail=false
case $code in
0) ;;
2) [[ $level == none ]] || fail=true ;;
*) fail=true ;;
esac
output fail "$fail"
exit 0
