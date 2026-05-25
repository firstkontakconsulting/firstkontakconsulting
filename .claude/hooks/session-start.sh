#!/bin/bash
set -euo pipefail

# SessionStart hook for Claude Code on the web.
# Auto-detects common dependency manifests and installs them so tests and
# linters are ready. Safe to run on an empty repo (it simply does nothing).
# Add stack-specific steps below as the project grows.

# Only run in the remote (Claude Code on the web) environment.
if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
  exit 0
fi

cd "${CLAUDE_PROJECT_DIR:-.}"

# Node.js
if [ -f package.json ]; then
  if [ -f pnpm-lock.yaml ] && command -v pnpm >/dev/null 2>&1; then
    pnpm install
  elif [ -f yarn.lock ] && command -v yarn >/dev/null 2>&1; then
    yarn install
  elif command -v npm >/dev/null 2>&1; then
    npm install
  fi
fi

# Python
if [ -f pyproject.toml ] || [ -f requirements.txt ]; then
  if command -v uv >/dev/null 2>&1 && [ -f uv.lock ]; then
    uv sync
  elif command -v poetry >/dev/null 2>&1 && [ -f poetry.lock ]; then
    poetry install
  elif command -v pip >/dev/null 2>&1; then
    [ -f requirements.txt ] && pip install -r requirements.txt
    [ -f pyproject.toml ] && pip install -e . || true
  fi
fi

# Go
if [ -f go.mod ] && command -v go >/dev/null 2>&1; then
  go mod download
fi

# Rust
if [ -f Cargo.toml ] && command -v cargo >/dev/null 2>&1; then
  cargo fetch
fi

# Ruby
if [ -f Gemfile ] && command -v bundle >/dev/null 2>&1; then
  bundle install
fi

echo "session-start hook complete"
