# Qwen4-35B-A3B (QUASAR-QAT) ローカルサーバー起動パッケージ

`llama.cpp` の `llama-server -hf` を使って、Hugging Face から `QUASAR-QAT/Qwen4-35B-A3B-GGUF`（デフォルト量子化: `IQ2_XXS`）を自動取得・キャッシュ管理しながらローカルサーバーを起動するスクリプトです。

既存の `qwen4`（Unsloth 版）と同じ構成に倣いつつ、Apple M2（16GB）および QUASAR-QAT 同梱の更新版 MTP ヘッド向けに最適化しています。

## 1. 前提条件

HTTPS（`-hf` ダウンロード）対応済みの `llama.cpp`（`llama-server`）が必要です。

### ソースからビルドする場合（推奨: 更新が簡単）
このフォルダの親（`../../llama.cpp`）にソースを置いてビルドすると、`start-server.sh` が `../../llama.cpp/build/bin/llama-server` を自動検出します。macOS で Homebrew の OpenSSL が無い環境でも `-hf` を使えるよう、`-DLLAMA_BUILD_LIBRESSL=ON` を付けてビルドします。

```bash
git clone --depth 1 https://github.com/ggml-org/llama.cpp ../../llama.cpp
cd ../../llama.cpp
cmake -B build -DLLAMA_BUILD_LIBRESSL=ON && cmake --build build --config Release -j
```

### llama.cpp の更新
```bash
../update-llama.sh
```
最新の master を取得し、`-DLLAMA_BUILD_LIBRESSL=ON` 付きで再ビルドします。cmake が PATH になければ `../.cmake-venv/bin/cmake` を使います。

## 2. 起動方法

```bash
chmod +x start-server.sh
./start-server.sh
```

- **初回起動時**: Hugging Face からモデル（本体 + n-gram PLE 表の 2 分割、計約 23.4GB）が自動ダウンロードされ、`llama.cpp` のキャッシュ（macOS 既定: `~/Library/Caches/llama.cpp`）に保存されます。
- **2回目以降**: キャッシュ済みのモデルを再利用して起動します。
- 起動後、ブラウザで `http://127.0.0.1:8080`（Web UI）または `http://127.0.0.1:8080/v1`（OpenAI 互換 API）にアクセスできます。

## 3. オフライン起動・ビジョン有効化

```bash
# ネットワークを使わずキャッシュから起動
./start-server.sh --offline

# ビジョン機能（mmproj、GPU メモリ +約0.6〜0.9GB）を有効にして起動
LLAMA_MMPROJ=on ./start-server.sh

# 長文入力（プリフィル速度）を最優先したい場合は ngram-mod に切替
LLAMA_SPEC_TYPE=ngram-mod ./start-server.sh --offline
```

キャッシュ保存先を変更したい場合は `LLAMA_CACHE` 環境変数を指定してください。
```bash
LLAMA_CACHE=/path/to/cache ./start-server.sh
```

## 4. 主な環境変数（任意）

| 環境変数 | デフォルト値 | 説明 |
|---|---|---|
| `LLAMA_HF_REPO` | `QUASAR-QAT/Qwen4-35B-A3B-GGUF:IQ2_XXS` | Hugging Face リポジトリと量子化指定 |
| `LLAMA_ALIAS` | `Qwen4-35B-A3B` | API 上のモデル名 |
| `LLAMA_HOST` | `127.0.0.1` | バインドするホスト |
| `LLAMA_PORT` | `8080` | 待ち受けポート |
| `LLAMA_CTX_SIZE` | `32768` | コンテキスト長 |
| `LLAMA_THREADS` | `4` | CPU スレッド数 |
| `LLAMA_MMPROJ` | `off` | ビジョン（`mmproj`）の有効化（`off` で `--no-mmproj` を付与） |
| `LLAMA_SPEC_TYPE` | `draft-mtp` | 投機的デコード方式（`draft-mtp` / `ngram-mod` / `none`） |
| `LLAMA_SPEC_DRAFT_N_MAX` | `3` | `draft-mtp` 時の最大ドラフトトークン数 |
| `LLAMA_SERVER` | 自動検出 | `llama-server` バイナリのパス |
| `HF_TOKEN` | 未設定 | Hugging Face アクセストークン（必要な場合） |

追加の `llama-server` オプションはそのまま引数として渡せます。
```bash
./start-server.sh --port 9000 --offline
```

### 量子化サイズを変更する場合
16GB Mac では `IQ2_XXS`（本体 11.86GB）を既定としていますが、`LLAMA_HF_REPO` で他サイズも起動できます。

- `QUASAR-QAT/Qwen4-35B-A3B-GGUF:IQ1_S`（本体 9.74GB / GPU 8.94GB）: 全層 GPU 載せで最速、精度は 1-bit 相応
- `QUASAR-QAT/Qwen4-35B-A3B-GGUF:IQ2_XXS`（本体 11.86GB / GPU 11.06GB）: **既定**。16GB Mac で速度と精度のバランスが最良
- `QUASAR-QAT/Qwen4-35B-A3B-GGUF:IQ2_S`（本体 13.38GB / GPU 12.58GB）: 高精度だが 16GB 機では CPU 退避が増加
- `QUASAR-QAT/Qwen4-35B-A3B-GGUF:Q2_K_XL`（本体 14.00GB / GPU 13.20GB）: 本来 24GB Mac / 16GB GPU 向け（16GB Mac では CPU 退避・スワップ増に注意）

## 5. OpenAI 互換 API の使い方

`http://127.0.0.1:8080/v1` で OpenAI 互換 API を提供します（既定では API キー不要）。

```bash
# モデル一覧
curl http://127.0.0.1:8080/v1/models

# チャット補完
curl http://127.0.0.1:8080/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "Qwen4-35B-A3B",
    "messages": [{"role": "user", "content": "こんにちは"}],
    "max_tokens": 512
  }'
```

- 思考過程は `reasoning_content`、最終回答は `content` に分かれて返ります（`--reasoning-format deepseek`）。
- `--api-key <KEY>` 付きで起動した場合は `-H "Authorization: Bearer <KEY>"` を追加してください。

## 6. 動作確認環境・メモリ使用量

本スクリプトの既定値は、次の端末で最適化・検証したものです。

| 項目 | 内容 |
|---|---|
| 端末 | Apple M2（8コア: 性能4 + 効率4）、GPU 8コア、ユニファイドメモリ 16GB |
| Metal の使用上限 | 約 12.7GB（`recommendedMaxWorkingSetSize = 12713.12 MB`） |
| llama.cpp | `llama-server` 1.1.1-dev（commit `7bc9394`, LibreSSL 4.4.1 有効） |
| モデル | `QUASAR-QAT/Qwen4-35B-A3B-GGUF:IQ2_XXS`（本体 11.86GB + n-gram 11.52GB） |
| 実測性能 | 生成 平均 **19.92 tokens/s**（最大 21.09 t/s）、入力処理 **155.3 tokens/s**（1982トークン） |

### メモリ使用量の目安（上記の端末・既定設定）

`llama-server -v` の実ロードログから集計した値です。

| 配置 | 項目 | サイズ |
|---|---|---|
| GPU（Metal） | モデルの重み（`MTL0_Mapped`） | 約 10,183 MiB（約 9.94 GiB） |
| GPU（Metal） | KV キャッシュ（`q8_0`・32768 + MTP ドラフト） | 505 MiB（本体 425 + MTP 80） |
| GPU（Metal） | 再帰状態・回転・`h_nextn` バッファ | 約 139 MiB |
| GPU（Metal） | 計算バッファ（本体 + MTP） | 約 311 MiB |
| **GPU 合計** | | **約 11,138 MiB（約 10.88 GiB）／ 空き 12,123 MiB** |
| CPU（mmap） | n-gram PLE 埋め込み表（`--lazy-mode on` で必要行のみ読込） | 約 10,987 MiB（約 10.73 GiB） |
| CPU（mmap/repack） | `--fit` で CPU に退避した 4 層分の MoE エキスパート | 約 1,113 MiB（約 1.09 GiB） |

検証の詳細（投機的デコードの比較や計測条件）は [VERIFICATION.md](VERIFICATION.md) にまとめています。

## 7. 参考リンク（モデルカード・ベンチマーク）

- [QUASAR-QAT/Qwen4-35B-A3B-GGUF](https://huggingface.co/QUASAR-QAT/Qwen4-35B-A3B-GGUF) — 量子化別の KLD・AIME 2025・GPQA-Diamond および他量子化との比較ベンチマーク
- [QUASAR プロジェクトページ](https://quasar-qat.github.io/) / [論文 (arXiv:2608.13966)](https://arxiv.org/abs/2608.13966)
- [Qwen/Qwen4-35B-A3B](https://huggingface.co/Qwen/Qwen4-35B-A3B) — ベースモデル（Qwen 公式）
