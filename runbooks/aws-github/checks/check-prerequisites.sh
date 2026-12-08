#!/bin/bash
# Verify the local CLI tools this runbook depends on are installed and on PATH.
set -uo pipefail

missing=0
for tool in git mise aws jq; do
  if command -v "$tool" >/dev/null 2>&1; then
    log_info "$tool found: $(command -v "$tool")"
  else
    log_error "$tool is not installed or not on your PATH"
    missing=1
  fi
done

# Runbooks v0.35 and earlier point scripts at their bundled boilerplate with
# BOILERPLATE_BIN; the rebuilt app doesn't. The setup step then uses boilerplate
# from PATH, or runs it with mise.
bp="${BOILERPLATE_BIN:-}"
if [ -n "$bp" ] && { [ -x "$bp" ] || command -v "$bp" >/dev/null 2>&1; }; then
  log_info "boilerplate found: $bp (provided by the Runbooks app)"
elif command -v boilerplate >/dev/null 2>&1; then
  log_info "boilerplate found: $(command -v boilerplate)"
elif command -v mise >/dev/null 2>&1; then
  log_info "boilerplate is not on your PATH: the setup step runs it with mise (boilerplate@0.17.1)"
else
  log_error "boilerplate is not available, and there is no mise to run it with"
  missing=1
fi

if [ "$missing" -ne 0 ]; then
  log_error "Install the missing tools listed above, then run this check again."
  log_error "git: https://git-scm.com/downloads | mise: https://mise.jdx.dev | aws: https://docs.aws.amazon.com/cli/"
  exit 1
fi

log_info "All prerequisites are installed."
exit 0
