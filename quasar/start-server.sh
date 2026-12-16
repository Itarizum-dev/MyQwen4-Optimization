#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# llama-server の自動検出（環境変数 -> 同梱/親/リポジトリ親の llama.cpp -> PATH）
find_llama_server() {
  if [[ -n "${LLAMA_SERVER:-}" ]]; then
    echo "${LLAMA_SERVER}"
    return 0
  fi
  if [[ -n "${LLAMA_DIR:-}" && -x "${LLAMA_DIR}/llama-server" ]]; then
    echo "${LLAMA_DIR}/llama-server"
    return 0
  fi
  # ソースビルド版 (~/LLM/llama.cpp/build/bin。../update-llama.sh で更新)
  if [[ -x "${SCRIPT_DIR}/../../llama.cpp/build/bin/llama-server" ]]; then
    echo "${SCRIPT_DIR}/../../llama.cpp/build/bin/llama-server"
    return 0
  fi
  if [[ -x "${SCRIPT_DIR}/../llama.cpp/build/bin/llama-server" ]]; then
    echo "${SCRIPT_DIR}/../llama.cpp/build/bin/llama-server"
    return 0
  fi
  if [[ -x "${SCRIPT_DIR}/llama.cpp/llama-server" ]]; then
    echo "${SCRIPT_DIR}/llama.cpp/llama-server"
    return 0
  fi
  if [[ -x "${SCRIPT_DIR}/../llama.cpp/llama-server" ]]; then
    echo "${SCRIPT_DIR}/../llama.cpp/llama-server"
    return 0
  fi
  if [[ -x "${SCRIPT_DIR}/../../llama.cpp/llama-server" ]]; then
    echo "${SCRIPT_DIR}/../../llama.cpp/llama-server"
    return 0
  fi
  if command -v llama-server >/dev/null 2>&1; then
    command -v llama-server
    return 0
  fi
  return 1
}

if ! LLAMA_BIN="$(find_llama_server)"; then
  cat >&2 <<'EOF'
Error: llama-server が見つかりません。
以下のいずれかの方法で llama.cpp を導入してください:
  1. リポジトリ親にソースビルド:
       ../update-llama.sh
  2. Homebrew でインストール (macOS):
       brew install llama.cpp
  3. llama.cpp バイナリを配置し、パスを指定:
       LLAMA_SERVER=/path/to/llama-server ./start-server.sh
EOF
  exit 1
fi

HF_REPO="${LLAMA_HF_REPO:-QUASAR-QAT/Qwen4-35B-A3B-GGUF:IQ2_XXS}"
MODEL_ALIAS="${LLAMA_ALIAS:-Qwen4-35B-A3B}"
HOST="${LLAMA_HOST:-127.0.0.1}"
PORT="${LLAMA_PORT:-8080}"
CTX_SIZE="${LLAMA_CTX_SIZE:-32768}"
THREADS="${LLAMA_THREADS:-4}"
MMPROJ_MODE="${LLAMA_MMPROJ:-off}"
SPEC_TYPE="${LLAMA_SPEC_TYPE:-draft-mtp}"
SPEC_DRAFT_N_MAX="${LLAMA_SPEC_DRAFT_N_MAX:-3}"

EXTRA_ARGS=()
if [[ "${MMPROJ_MODE}" == "off" || "${MMPROJ_MODE}" == "0" || "${MMPROJ_MODE}" == "false" ]]; then
  EXTRA_ARGS+=(--no-mmproj)
fi

if [[ "${SPEC_TYPE}" == "draft-mtp" ]]; then
  EXTRA_ARGS+=(--spec-type draft-mtp --spec-draft-n-max "${SPEC_DRAFT_N_MAX}")
elif [[ -n "${SPEC_TYPE}" && "${SPEC_TYPE}" != "none" ]]; then
  EXTRA_ARGS+=(--spec-type "${SPEC_TYPE}")
fi

echo "Using llama-server: ${LLAMA_BIN}"
echo "Model (Hugging Face): ${HF_REPO}"
echo "Vision (mmproj): ${MMPROJ_MODE}"
echo "Speculative decoding: ${SPEC_TYPE}"
echo "Listening on: http://${HOST}:${PORT}"

exec "${LLAMA_BIN}" \
  -hf "${HF_REPO}" \
  --alias "${MODEL_ALIAS}" \
  --host "${HOST}" \
  --port "${PORT}" \
  -c "${CTX_SIZE}" \
  -np 1 \
  -t "${THREADS}" \
  --fit on \
  --fit-target 1024 \
  --load-mode mmap \
  --lazy-mode on \
  -fa on \
  -ctk q8_0 \
  -ctv q8_0 \
  -cram 512 \
  --jinja \
  --reasoning-format deepseek \
  --temp 1.0 \
  --top-p 0.95 \
  --top-k 20 \
  --min-p 0.0 \
  "${EXTRA_ARGS[@]}" \
  "$@"
