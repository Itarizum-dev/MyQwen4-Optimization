# Qwen4-35B-A3B ローカルサーバー起動パッケージ

`llama.cpp` の `llama-server -hf` を使って、Hugging Face から `unsloth/Qwen4-35B-A3B-GGUF`（デフォルト量子化: `UD-IQ2_XXS`）を自動取得・キャッシュ管理しながらローカルサーバーを起動するスクリプトです。

## 1. 前提条件

`llama.cpp`（`llama-server`）が必要です。

### macOS (Homebrew)
```bash
brew install llama.cpp
```

### バイナリを直接配置する場合
[llama.cpp Releases](https://github.com/ggml-org/llama.cpp/releases) からバイナリを取得し、以下のいずれかに配置してください。
- このフォルダ内の `./llama.cpp/llama-server`
- 親フォルダの `../llama.cpp/llama-server`
- または環境変数 `LLAMA_SERVER=/path/to/llama-server` を指定

### ソースからビルドする場合（推奨: 更新が簡単）
このフォルダの親（`../llama.cpp`）にソースを置いてビルドすると、`start-qwen4-server.sh` が `../llama.cpp/build/bin/llama-server` を自動検出します。cmake が必要です（`pip install cmake` や `brew install cmake` など）。

```bash
git clone --depth 1 https://github.com/ggml-org/llama.cpp ../llama.cpp
cd ../llama.cpp
cmake -B build && cmake --build build --config Release -j
```

### llama.cpp の更新
```bash
./update-llama.sh
```
最新の master を取得して再ビルドします（上記のソースビルド版が対象）。cmake が PATH になければ `../.cmake-venv/bin/cmake` を使います。Homebrew 版は `brew upgrade llama.cpp`、バイナリ配置版は Releases から差し替えてください。

## 2. 起動方法

```bash
chmod +x start-qwen4-server.sh
./start-qwen4-server.sh
```

- **初回起動時**: Hugging Face からモデルが自動ダウンロードされ、`llama.cpp` のキャッシュ（デフォルト: `~/.cache/llama.cpp`）に保存されます。
- **2回目以降**: キャッシュ済みのモデルを再利用して起動します。
- 起動後、ブラウザで `http://127.0.0.1:8080`（Web UI）または `http://127.0.0.1:8080/v1`（OpenAI 互換 API）にアクセスできます。

## 3. オフライン起動

```bash
# ネットワークを使わずキャッシュから起動
./start-qwen4-server.sh --offline
```

キャッシュ保存先を変更したい場合は `LLAMA_CACHE` 環境変数を指定してください。
```bash
LLAMA_CACHE=/path/to/cache ./start-qwen4-server.sh
```

## 4. 主な環境変数（任意）

| 環境変数 | デフォルト値 | 説明 |
|---|---|---|
| `LLAMA_HF_REPO` | `unsloth/Qwen4-35B-A3B-GGUF:UD-IQ2_XXS` | Hugging Face リポジトリと量子化指定 |
| `LLAMA_ALIAS` | `Qwen4-35B-A3B` | API 上のモデル名 |
| `LLAMA_HOST` | `127.0.0.1` | バインドするホスト |
| `LLAMA_PORT` | `8080` | 待ち受けポート |
| `LLAMA_CTX_SIZE` | `32768` | コンテキスト長 |
| `LLAMA_THREADS` | `4` | CPU スレッド数 |
| `LLAMA_SERVER` | 自動検出 | `llama-server` バイナリのパス |
| `HF_TOKEN` | 未設定 | Hugging Face アクセストークン（必要な場合） |

追加の `llama-server` オプションはそのまま引数として渡せます。
```bash
./start-qwen4-server.sh --port 9000 --offline
```

## 5. OpenAI 互換 API の使い方

`http://127.0.0.1:8080/v1` で OpenAI 互換 API を提供します（既定では API キー不要）。`model` には `LLAMA_ALIAS`（既定: `Qwen4-35B-A3B`）を指定します。

```bash
# モデル一覧
curl http://127.0.0.1:8080/v1/models

# チャット補完（"stream": true を加えるとストリーミング。curl は -N を付ける）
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

## 6. 動作確認環境・前提

本スクリプトの既定値は、次の端末で最適化・検証したものです。

| 項目 | 内容 |
|---|---|
| 端末 | Apple M2（8コア: 性能4 + 効率4）、GPU 8コア、ユニファイドメモリ 16GB |
| Metal の使用上限 | 約12.7GB（`recommendedMaxWorkingSetSize`） |
| OS | macOS（Darwin 27.2.0） |
| llama.cpp | `llama-server` version 1.1.1-dev（build 13098, commit 7b9a6d7ec） |
| モデル | `unsloth/Qwen4-35B-A3B-GGUF:UD-IQ2_XXS`（約22GiB、2分割） |
| 実測性能 | 生成 約18 tokens/s、入力処理 約137 tokens/s（約1500トークン） |

### メモリ使用量の目安（上記の端末・既定設定）

`llama-server -v` のログ（実ロード時の値）から集計したものです。

| 配置 | 項目 | サイズ |
|---|---|---|
| GPU（Metal） | モデルの重み | 約 9,264 MiB（約 9.05GiB） |
| GPU（Metal） | KV キャッシュ（q8_0・コンテキスト 32768） | 425 MiB |
| GPU（Metal） | 再帰状態バッファ・回転バッファ | 約 68 MiB |
| GPU（Metal） | 計算バッファ | 約 198 MiB |
| **GPU 合計** | | **約 9,955 MiB（約 9.7GiB）／ 空き 12,123 MiB** |
| CPU（mmap） | n-gram 埋め込み表（lazy-mode でディスクから必要な行のみ読込） | 約 10,987 MiB（約 10.7GiB） |
| CPU（mmap） | 上記以外（`--fit` が CPU に置いたレイヤ 38〜40 のエキスパートなど） | 約 1,585 MiB |

- `--fit` の判定結果は、全 42 層を GPU に配置し、レイヤ 38〜40 の MoE エキスパート（38 層は FFN も）のみ CPU に配置、というものでした。
- 重みは mmap のまま使うため、上の値は確保量です。実際にメモリ上にあるページ数は、アクセスに応じて変わります。
- GPU 側の余裕は約 2.4GiB です。コンテキスト長を大きくすると KV キャッシュが増え、この余裕が減ります（コンテキスト 65536 では生成 15.5 t/s に低下しました）。

メモリ量や GPU が異なる端末では、最適値が変わります。特に次の設定は、メモリに余裕のある端末向けの値をそのまま流用すると、この端末のようにメモリ不足で起動後にクラッシュすることがあります。

- `--fit`（本スクリプトは `on`。`off` + `-ngl all` は 16GB では不可）
- `-c`（コンテキスト長。32768 を既定としています）
- `-ctk` / `-ctv`（KV キャッシュの型。q8_0 を既定としています）

検証の詳細（比較した設定、計測値、失敗した構成）は、別ドキュメント `VERIFICATION.md` にまとめています。
