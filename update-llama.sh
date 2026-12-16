#!/usr/bin/env bash
# llama.cpp を最新化して再ビルドする (~/LLM/llama.cpp はソースビルド版)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LLAMA_SRC="${LLAMA_SRC:-${SCRIPT_DIR}/../llama.cpp}"
CMAKE_VENV="${CMAKE_VENV:-${SCRIPT_DIR}/../.cmake-venv}"

# cmake: PATH 上 -> venv の順に使う
if ! command -v cmake >/dev/null 2>&1; then
  [[ -x "${CMAKE_VENV}/bin/cmake" ]] || { echo "cmake が見つかりません" >&2; exit 1; }
  export PATH="${CMAKE_VENV}/bin:${PATH}"
fi

cd "${LLAMA_SRC}"
echo "更新前: $(git log -1 --format='%h %ad' --date=short)"
git fetch --depth 1 origin master
git reset --hard FETCH_HEAD
cmake -B build -DLLAMA_BUILD_LIBRESSL=ON
cmake --build build --config Release -j
echo "更新後: $(./build/bin/llama-server --version 2>&1 | head -1)"
