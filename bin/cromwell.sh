#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: cromwell.sh [options] <target-directory>

Bootstrap a new project repository with CI, docs, and guardrails.

Options:
  --description TEXT    Seed README.md with the provided description.
  --license NAME        License template to apply (default: MIT).
  --codeowner HANDLE    GitHub handle (e.g., @org/team) for CODEOWNERS.
  --branch NAME         Default git branch (default: main).
  --no-git              Skip git init and git config steps.
  --initial-commit      Create an initial commit after scaffolding.
  -h, --help            Show this help and exit.

Environment overrides:
  AUTHOR_NAME, AUTHOR_EMAIL, CODEOWNER_FALLBACK
USAGE
}

info() {
  printf '[cromwell] %s\n' "$*" >&2
}

warn() {
  printf '[cromwell] warn: %s\n' "$*" >&2
}

fail() {
  printf '[cromwell] error: %s\n' "$*" >&2
  exit 1
}

ensure_command() {
  local cmd="$1"
  command -v "$cmd" >/dev/null 2>&1 || fail "Required command '$cmd' not found"
}

render_mit_license() {
  local year="$1"
  local holder="$2"
  cat <<LICENSE_TEMPLATE
MIT License

Copyright (c) $year $holder

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
LICENSE_TEMPLATE
}

render_editorconfig() {
  cat <<'EDITORCONFIG'
root = true

[*]
charset = utf-8
end_of_line = lf
insert_final_newline = true
indent_style = space
indent_size = 2
trim_trailing_whitespace = true

[*.md]
trim_trailing_whitespace = false
EDITORCONFIG
}

render_gitignore() {
  cat <<'GITIGNORE'
# OS files
.DS_Store
Thumbs.db

# Editors
.idea/
.vscode/

# Environments
venv/
.env
.env.*
node_modules/
__pycache__/
*.pyc

# Build artifacts
/dist/
/build/
coverage/

# Logs
*.log
GITIGNORE
}

render_readme() {
  local name="$1"
  local description="$2"
  local body
  if [[ -n "$description" ]]; then
    body="$description"
  else
    body="TODO: Add a concise project description."
  fi
  cat <<README_TEMPLATE
# $name

$body

## Getting Started
- 

## Contributing
See [CONTRIBUTING.md](CONTRIBUTING.md).
README_TEMPLATE
}

render_agents() {
  local codeowner="$1"
  cat <<AGENTS_TEMPLATE
# Repository Guidelines

## Automation Agent Notes
- Codex and CI jobs rely on credentials stored in \$HOME/.config/gh/hosts.yml.
- Never echo raw tokens or secrets into build logs.

## Review Standards
- CODEOWNERS enforce approvals from $codeowner before merging.
- Pull requests must complete the verification checklist.
AGENTS_TEMPLATE
}

render_pr_template() {
  cat <<'PR_TEMPLATE'
## Summary
- 

## Verification
- [ ] `make lint`
- [ ] `make test`
- [ ] Additional manual checks documented below

### Notes
```
# Provide logs, screenshots, or extra context
```
PR_TEMPLATE
}

render_ci_workflow() {
  cat <<'CI_WORKFLOW'
name: CI

on:
  push:
    branches: [ main ]
  pull_request:

jobs:
  lint:
    runs-on: ubuntu-latest
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v5
        with:
          python-version: '3.11'
      - name: Install tooling
        run: |
          pip install pre-commit
          sudo apt-get update
          sudo apt-get install -y shellcheck shfmt
      - name: Run pre-commit checks
        run: pre-commit run --all-files --show-diff-on-failure

  smoke:
    runs-on: ubuntu-latest
    needs: lint
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@v4
      - name: Smoke test placeholder
        run: |
          if [ -f bin/smoke-test.sh ]; then
            bash bin/smoke-test.sh
          else
            echo "No smoke test defined";
          fi
CI_WORKFLOW
}

render_settings() {
  local branch="$1"
  local context="$2"
  cat <<SETTINGS_TEMPLATE
# Managed repository settings (requires Probot Settings app)
repository:
  default_branch: $branch
branches:
  - name: $branch
    protection:
      required_status_checks:
        strict: true
        contexts:
          - "$context"
      enforce_admins: true
      required_linear_history: true
      allow_force_pushes: false
      allow_deletions: false
      required_pull_request_reviews:
        require_code_owner_reviews: true
        required_approving_review_count: 1
        dismiss_stale_reviews: true
        required_review_thread_resolution: true
      restrictions: null
      required_conversation_resolution: true
      lock_branch: false
SETTINGS_TEMPLATE
}

render_codeowners() {
  local handle="$1"
  cat <<CODEOWNERS_TEMPLATE
# CODEOWNERS ensures critical paths receive maintainer review.
* $handle
CODEOWNERS_TEMPLATE
}

render_makefile() {
  cat <<'MAKEFILE_TEMPLATE'
SHELL := /usr/bin/env bash

.PHONY: lint test format

lint:
	pre-commit run --all-files

format:
	pre-commit run shfmt --all-files

test:
	@echo "No automated tests defined." >&2
	@exit 0
MAKEFILE_TEMPLATE
}

render_precommit() {
  cat <<'PRECOMMIT_TEMPLATE'
repos:
  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v4.6.0
    hooks:
      - id: end-of-file-fixer
      - id: trailing-whitespace
      - id: check-added-large-files
  - repo: https://github.com/scop/pre-commit-shfmt
    rev: v3.7.0-1
    hooks:
      - id: shfmt
        args: [-i, '2']
  - repo: local
    hooks:
      - id: shellcheck
        name: shellcheck
        entry: shellcheck
        language: system
        files: '\\.(sh|bash)$'
PRECOMMIT_TEMPLATE
}

render_security() {
  cat <<'SECURITY_TEMPLATE'
# Security Policy

## Supported Versions
We maintain only the latest release. Please reach out even if you are unsure a vulnerability impacts users.

## Reporting a Vulnerability
Email security@example.com with reproduction steps and impact. Expect an initial response within two business days.
SECURITY_TEMPLATE
}

render_contributing() {
  cat <<'CONTRIBUTING_TEMPLATE'
# Contributing

## Development Workflow
1. Fork the repo and create a feature branch.
2. Run `make lint` and `make test` before pushing.
3. Open a draft PR early for feedback.
4. Complete the pull request template verification checklist.

## Commit Style
- Follow Conventional Commits (`feat:`, `fix:`, `docs:`, etc.).
- Keep changes focused; avoid tangled diffs.
CONTRIBUTING_TEMPLATE
}

render_issue_template() {
  cat <<'ISSUE_TEMPLATE'
## Summary

## Steps to reproduce

## Expected behaviour

## Actual behaviour

## Additional context
ISSUE_TEMPLATE
}

main() {
  local description=""
  local license="MIT"
  local codeowner=""
  local branch="main"
  local do_git=1
  local do_commit=0
  local target=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
    --description)
      [[ $# -ge 2 ]] || fail "--description requires an argument"
      description="$2"
      shift 2
      ;;
    --license)
      [[ $# -ge 2 ]] || fail "--license requires an argument"
      license="$2"
      shift 2
      ;;
    --codeowner)
      [[ $# -ge 2 ]] || fail "--codeowner requires an argument"
      codeowner="$2"
      shift 2
      ;;
    --branch)
      [[ $# -ge 2 ]] || fail "--branch requires an argument"
      branch="$2"
      shift 2
      ;;
    --no-git)
      do_git=0
      shift
      ;;
    --initial-commit)
      do_commit=1
      shift
      ;;
    -h | --help)
      usage
      return 0
      ;;
    *)
      if [[ -z "$target" ]]; then
        target="$1"
        shift
      else
        fail "Unexpected argument '$1'"
      fi
      ;;
    esac
  done

  [[ -n "$target" ]] || {
    usage
    return 1
  }

  ensure_command date
  if [[ "$do_git" -eq 1 ]]; then
    ensure_command git
  fi

  mkdir -p "$target"
  target="$(cd "$target" && pwd)"
  local project_name
  project_name="$(basename "$target")"

  local author_name
  author_name="${AUTHOR_NAME:-${GIT_AUTHOR_NAME:-$(git config --global user.name 2>/dev/null || echo "Your Name")}}"
  local author_email
  author_email="${AUTHOR_EMAIL:-${GIT_AUTHOR_EMAIL:-$(git config --global user.email 2>/dev/null || echo "you@example.com")}}"
  local year
  year="$(date +%Y)"

  local codeowner_handle
  codeowner_handle="${codeowner:-${CODEOWNER_FALLBACK:-@example/owners}}"

  if [[ "$do_git" -eq 1 ]]; then
    if [[ ! -d "$target/.git" ]]; then
      git init --initial-branch "$branch" "$target" >/dev/null
      info "Initialized git repository (branch $branch)"
    else
      info "Git repository already present"
    fi
  fi

  info "Generating scaffolding in $target"

  [[ -f "$target/README.md" ]] || render_readme "$project_name" "$description" >"$target/README.md"
  if [[ "$license" =~ ^[Mm][Ii][Tt]$ ]]; then
    [[ -f "$target/LICENSE" ]] || render_mit_license "$year" "$author_name" >"$target/LICENSE"
  else
    warn "Unknown license '$license'; LICENSE not generated"
  fi
  [[ -f "$target/.editorconfig" ]] || render_editorconfig >"$target/.editorconfig"
  [[ -f "$target/.gitignore" ]] || render_gitignore >"$target/.gitignore"
  [[ -f "$target/AGENTS.md" ]] || render_agents "$codeowner_handle" >"$target/AGENTS.md"
  [[ -f "$target/CONTRIBUTING.md" ]] || render_contributing >"$target/CONTRIBUTING.md"
  [[ -f "$target/SECURITY.md" ]] || render_security >"$target/SECURITY.md"
  [[ -f "$target/Makefile" ]] || render_makefile >"$target/Makefile"
  [[ -f "$target/.pre-commit-config.yaml" ]] || render_precommit >"$target/.pre-commit-config.yaml"

  mkdir -p "$target/.github/workflows"
  [[ -f "$target/.github/workflows/ci.yml" ]] || render_ci_workflow >"$target/.github/workflows/ci.yml"
  [[ -f "$target/.github/pull_request_template.md" ]] || render_pr_template >"$target/.github/pull_request_template.md"
  [[ -f "$target/.github/settings.yml" ]] || render_settings "$branch" "CI / lint" >"$target/.github/settings.yml"
  [[ -f "$target/.github/CODEOWNERS" ]] || render_codeowners "$codeowner_handle" >"$target/.github/CODEOWNERS"
  [[ -f "$target/.github/ISSUE_TEMPLATE.md" ]] || render_issue_template >"$target/.github/ISSUE_TEMPLATE.md"

  if [[ "$do_git" -eq 1 ]]; then
    git -C "$target" config user.name "$author_name" >/dev/null
    git -C "$target" config user.email "$author_email" >/dev/null
  fi

  if [[ "$do_git" -eq 1 && "$do_commit" -eq 1 ]]; then
    git -C "$target" add .
    git -C "$target" commit -m "chore: bootstrap repository" >/dev/null
    info "Created initial commit"
  fi

  cat <<SUMMARY

Bootstrap complete in $target.
Next steps:
  1. Review README.md, SECURITY.md, and CODEOWNERS.
  2. Install hooks: (cd $target && pre-commit install).
  3. Add remote and push: git remote add origin <url> && git push -u origin $branch.
SUMMARY
}

main "$@"
