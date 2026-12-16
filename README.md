# Qwen4-35B-A3B ローカルサーバー起動レシピ集（Apple M2 / 16GB 最適化）

`llama.cpp`（`llama-server -hf`）を使って、`Qwen4-35B-A3B` の量子化モデルを Apple Silicon Mac（16GB ユニファイドメモリ）で最適に起動するためのレシピ集です。

各モデルフォルダが単体で完結しており、起動スクリプト・詳細手順・実測検証記録を同梱しています。

## ディレクトリ構成

```text
qwen4/
├── README.md              # このファイル（全体概要・比較）
├── update-llama.sh        # 共通の llama.cpp 更新・再ビルドスクリプト（LibreSSL 対応）
├── quasar/                # QUASAR-QAT 版（個人量子化）
│   ├── start-server.sh
│   ├── README.md
│   └── VERIFICATION.md
└── unsloth/               # Unsloth Dynamic 版
    ├── start-server.sh
    ├── README.md
    └── VERIFICATION.md
```

## レシピ比較（Apple M2 / 16GB・同一条件実測）

同一の `llama-server`（commit `7bc9394`）・同一パラメータ・同一プロンプト（3種×200トークン生成 + 1982トークン入力）で揃えて実測した結果です。

| レシピ | モデル / 量子化 | 本体サイズ（+n-gram） | 最適 `--spec-type` | 生成平均 (t/s) | 入力処理 (1982 tok) | 詳細 |
|---|---|---|---|---:|---:|---|
| **[quasar/](quasar/)** | `QUASAR-QAT/Qwen4-35B-A3B-GGUF:IQ2_XXS` | 11.86 GB（+11.52 GB） | `draft-mtp` (`n=3`) | **20.07**（最大 21.33） | 145.6 t/s | [README](quasar/README.md) / [検証記録](quasar/VERIFICATION.md) |
| **[unsloth/](unsloth/)** | `unsloth/Qwen4-35B-A3B-GGUF:UD-IQ2_XXS` | 11.88 GB（+11.52 GB） | `ngram-mod` | **19.61** | **187.1 t/s** | [README](unsloth/README.md) / [検証記録](unsloth/VERIFICATION.md) |

### 同一条件での `--spec-type` 別詳細比較

| 構成 | Unsloth 生成 | Unsloth 入力 | Unsloth 採用率 | QUASAR 生成 | QUASAR 入力 | QUASAR 採用率 |
|---|---:|---:|---:|---:|---:|---:|
| `none` | 19.60 t/s | 177.5 t/s | — | 18.27 t/s | 184.4 t/s | — |
| `ngram-mod` | **19.61 t/s** | **187.1 t/s** | — | 18.31 t/s | 184.1 t/s | — |
| `draft-mtp` (`n=2`) | 18.78 t/s | 153.6 t/s | 63.0% | 19.87 t/s | 142.3 t/s | 69.0% |
| `draft-mtp` (`n=3`) | 15.93 t/s | 139.2 t/s | 47.7% | **20.07 t/s** | 145.6 t/s | **58.2%** |

- **Unsloth 版**は素のデコード（`none` / `ngram-mod`）が速く、`draft-mtp` は逆効果のため `ngram-mod` が最適です（長文入力も最速）。
- **QUASAR-QAT 版**は更新版 MTP ヘッドの採用率が高く、`draft-mtp`（`n=3`）で生成速度が逆転します。同梱のビジョン（`mmproj`）は GPU メモリ節約のため既定オフ（`LLAMA_MMPROJ=on` で有効化）としています。

この測定では、**生成を重視するなら QUASAR（20.07 t/s）**、**長文入力の処理を重視するなら Unsloth（187.1 t/s）** が速い結果でした。速度の比較であり、回答精度の優劣を示すものではありません。

## クイックスタート

初回は、どちらもモデル本体と n-gram 用データで約 23.4 GB をダウンロードします。ビジョン用ファイルやビルド領域は別に確保してください。`--offline` で起動するにはモデルがキャッシュ済みであることが前提です。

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

起動後、どちらも `http://127.0.0.1:8080`（Web UI）および `http://127.0.0.1:8080/v1`（OpenAI 互換 API）で利用できます。既定は同じ端末からのみ接続でき、API 認証はありません。別端末から利用する場合は、SSH トンネルなどで接続し、認証なしでネットワークに公開しないでください。

## 共通前提: `llama.cpp` のビルド・更新

各 `start-server.sh` は親ディレクトリの `../llama.cpp/build/bin/llama-server` を自動検出します。

```bash
# 初回ビルド（-hf ダウンロード用に LibreSSL を有効化）
git clone --depth 1 https://github.com/ggml-org/llama.cpp ../llama.cpp
(cd ../llama.cpp && cmake -B build -DLLAMA_BUILD_LIBRESSL=ON && cmake --build build --config Release -j)
```

**更新時の注意:** 現在の `update-llama.sh` は `git reset --hard` で上流の状態に合わせます。作業中のチェックアウトでは、未コミットの変更が消えたり、独自コミットがブランチから外れたりするため実行しないでください。使う場合は、作業と分けた更新専用クローンで実行してください。

## 参考リンク（モデルカード・ベンチマーク）

- [QUASAR-QAT/Qwen4-35B-A3B-GGUF](https://huggingface.co/QUASAR-QAT/Qwen4-35B-A3B-GGUF) — 量子化別の KLD・AIME 2025・GPQA-Diamond および Unsloth / ISTA-DASLab との比較ベンチマーク
- [QUASAR プロジェクトページ](https://quasar-qat.github.io/) / [論文 (arXiv:2608.13966)](https://arxiv.org/abs/2608.13966)
- [unsloth/Qwen4-35B-A3B-GGUF](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF) — Unsloth Dynamic 量子化モデルカード
- [Qwen/Qwen4-35B-A3B](https://huggingface.co/Qwen/Qwen4-35B-A3B) — ベースモデル（Qwen 公式）

