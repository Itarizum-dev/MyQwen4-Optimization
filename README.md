# Qwen4-35B-A3B ローカルサーバー起動レシピ集（Apple M2 / 16GB 最適化）

`llama.cpp`（`llama-server -hf`）を使って、`Qwen4-35B-A3B` の量子化モデルを Apple Silicon Mac（16GB ユニファイドメモリ）で最適に起動するためのレシピ集です。

各モデルフォルダが単体で完結しており、起動スクリプト・詳細手順・実測検証記録を同梱しています。

## ディレクトリ構成

```text
qwen4/
├── README.md              # このファイル（全体概要・比較）
├── update-llama.sh        # 共通の llama.cpp 更新・再ビルドスクリプト（LibreSSL 対応）
├── quasar/                # QUASAR-QAT 版（個人量子化・性能良）
│   ├── start-server.sh
│   ├── README.md
│   └── VERIFICATION.md
└── unsloth/               # Unsloth Dynamic 版
    ├── start-server.sh
    ├── README.md
    └── VERIFICATION.md
```

## レシピ比較（Apple M2 / 16GB 実測）

| レシピ | モデル / 量子化 | 本体サイズ（+n-gram） | 投機的デコード | 実測生成速度 | 実測入力処理 | 詳細 |
|---|---|---|---|---:|---:|---|
| **[quasar/](quasar/)**（性能良） | `QUASAR-QAT/Qwen4-35B-A3B-GGUF:IQ2_XXS` | 11.86 GB（+11.52 GB） | `draft-mtp` (`n=3`) | **19.92 t/s**（最大 21.09） | 155.3 t/s（1982 tok） | [README](quasar/README.md) / [検証記録](quasar/VERIFICATION.md) |
| **[unsloth/](unsloth/)** | `unsloth/Qwen4-35B-A3B-GGUF:UD-IQ2_XXS` | 11.88 GB（+11.52 GB） | `draft-mtp` (`n=2`) / `ngram-mod` | 約 18 t/s | 約 137 t/s（約 1500 tok） | [README](unsloth/README.md) / [検証記録](unsloth/VERIFICATION.md) |

- **QUASAR-QAT 版**は Dec-7 更新版の MTP ヘッドを同梱しており、M2 16GB 環境でも `draft-mtp`（`n=3`）が有効に機能して高速化します。同梱のビジョン（`mmproj`）は GPU メモリ節約のため既定オフ（`LLAMA_MMPROJ=on` で有効化）としています。

## クイックスタート

### QUASAR-QAT 版を起動
```bash
./quasar/start-server.sh
# オフライン起動
./quasar/start-server.sh --offline
# ビジョン（mmproj）有効化
LLAMA_MMPROJ=on ./quasar/start-server.sh
```

### Unsloth 版を起動
```bash
./unsloth/start-server.sh
# オフライン起動
./unsloth/start-server.sh --offline
```

起動後、どちらも `http://127.0.0.1:8080`（Web UI）および `http://127.0.0.1:8080/v1`（OpenAI 互換 API）で利用できます。

## 共通前提: `llama.cpp` のビルド・更新

各 `start-server.sh` は親ディレクトリの `../llama.cpp/build/bin/llama-server` を自動検出します。

```bash
# 初回ビルド（-hf ダウンロード用に LibreSSL を有効化）
git clone --depth 1 https://github.com/ggml-org/llama.cpp ../llama.cpp
cd ../llama.cpp
cmake -B build -DLLAMA_BUILD_LIBRESSL=ON && cmake --build build --config Release -j

# 以降の更新
./update-llama.sh
```

## 参考リンク（モデルカード・ベンチマーク）

- [QUASAR-QAT/Qwen4-35B-A3B-GGUF](https://huggingface.co/QUASAR-QAT/Qwen4-35B-A3B-GGUF) — 量子化別の KLD・AIME 2025・GPQA-Diamond および Unsloth / ISTA-DASLab との比較ベンチマーク
- [QUASAR プロジェクトページ](https://quasar-qat.github.io/) / [論文 (arXiv:2608.13966)](https://arxiv.org/abs/2608.13966)
- [unsloth/Qwen4-35B-A3B-GGUF](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF) — Unsloth Dynamic 量子化モデルカード
- [Qwen/Qwen4-35B-A3B](https://huggingface.co/Qwen/Qwen4-35B-A3B) — ベースモデル（Qwen 公式）

