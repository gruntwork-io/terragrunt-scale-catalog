#!/bin/bash
# Discover the newest release of everything this bootstrap pins: the terragrunt-scale-catalog
# itself, plus Terragrunt and the two IaC binaries.
#
# Publishes catalog_ref, terragrunt_version, opentofu_version and terraform_version to
# $RUNBOOK_OUTPUT. The generate step uses each one unless you overrode that field in the form
# below, so the defaults track upstream instead of going stale in this file.
#
# Nothing here is fatal: an unresolved value simply leaves the generate step falling back to your
# form input and then to a built-in pin, so being offline never blocks the runbook.
set -uo pipefail

# mise is the tool this runbook already uses to install and pin Terragrunt/OpenTofu/Terraform, so
# its registry is also the right place to ask what the newest version of each one is.
latest_tool_version() {
  tool=$1
  command -v mise >/dev/null 2>&1 || { printf ''; return 0; }
  version=$(mise latest "$tool" 2>/dev/null | tail -1)
  case $version in
    ''|*[!0-9.]*) printf '' ;;
    *) printf '%s' "$version" ;;
  esac
}

# run_limited SECONDS OUT ERR COMMAND...: run COMMAND with its output in the files OUT and ERR, and
# stop it after SECONDS, returning 124 as timeout(1) does. macOS has no timeout(1), and a stalled
# connection would otherwise hang until the system's TCP timeout (75 seconds on macOS).
run_limited() {
  local secs=$1 out=$2 err=$3 waited=0
  shift 3
  "$@" >"$out" 2>"$err" &
  local pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$waited" -ge $((secs * 10)) ]; then
      kill -TERM "$pid" 2>/dev/null
      wait "$pid" 2>/dev/null
      return 124
    fi
    sleep 0.1
    waited=$((waited + 1))
  done
  wait "$pid"
}

# The newest catalog release tag. Each attempt gets 20 seconds and the lookup gets three, because a
# miss here pins whatever release the setup step has built in, which can be several releases old.
# Each failed attempt is logged with git's own words, so a miss is never silent.
latest_catalog_ref() {
  local attempt rc out err
  out=$(mktemp) err=$(mktemp)
  for attempt in 1 2 3; do
    run_limited 20 "$out" "$err" git ls-remote --tags --refs --sort=-v:refname \
      https://github.com/gruntwork-io/terragrunt-scale-catalog.git 'v*'
    rc=$?
    if [ "$rc" -eq 0 ] && [ -s "$out" ]; then
      head -1 "$out" | sed 's#.*refs/tags/##'
      rm -f "$out" "$err"
      return 0
    fi
    if [ "$rc" -eq 124 ]; then
      log_warn "Listing the catalog's releases timed out after 20 seconds (attempt ${attempt} of 3)."
    else
      log_warn "Listing the catalog's releases failed with exit ${rc} (attempt ${attempt} of 3): $(tr '\n' ' ' <"$err" | cut -c1-300)"
    fi
    [ "$attempt" -lt 3 ] && sleep 2
  done
  rm -f "$out" "$err"
  return 1
}

log_info "Resolving the latest terragrunt-scale-catalog release tag..."
CATALOG_REF=$(latest_catalog_ref)

log_info "Resolving the latest Terragrunt, OpenTofu and Terraform releases..."
TERRAGRUNT_VERSION=$(latest_tool_version terragrunt)
OPENTOFU_VERSION=$(latest_tool_version opentofu)
TERRAFORM_VERSION=$(latest_tool_version terraform)

{
  echo "catalog_ref=${CATALOG_REF}"
  echo "terragrunt_version=${TERRAGRUNT_VERSION}"
  echo "opentofu_version=${OPENTOFU_VERSION}"
  echo "terraform_version=${TERRAFORM_VERSION}"
} >> "$RUNBOOK_OUTPUT"

log_info "Catalog release:    ${CATALOG_REF:-<unresolved>}"
log_info "Terragrunt:         ${TERRAGRUNT_VERSION:-<unresolved>}"
log_info "OpenTofu:           ${OPENTOFU_VERSION:-<unresolved>}"
log_info "Terraform:          ${TERRAFORM_VERSION:-<unresolved>}"

unresolved=""
[ -n "$CATALOG_REF" ] || unresolved="${unresolved} catalog"
[ -n "$TERRAGRUNT_VERSION" ] || unresolved="${unresolved} terragrunt"
[ -n "$OPENTOFU_VERSION" ] || unresolved="${unresolved} opentofu"
[ -n "$TERRAFORM_VERSION" ] || unresolved="${unresolved} terraform"
if [ -n "$unresolved" ]; then
  log_warn "Could not resolve:${unresolved}. For each, the generate step uses your form value if you"
  log_warn "changed it, and otherwise its built-in pin, which may be older than the newest release."
  log_warn "Run this step again to retry."
fi

log_info "Every field below is left on latest by default and takes the value above. Change one only"
log_info "if you need a specific version pinned."
exit 0
