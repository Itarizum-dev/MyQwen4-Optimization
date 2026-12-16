# 起動パラメータ検証記録（Apple M2 / 16GB）

検証日: 2026-12-16 / `llama-server` 1.1.1-dev (commit `7bc9394`, LibreSSL ビルド) / モデル `QUASAR-QAT/Qwen4-35B-A3B-GGUF:IQ2_XXS`

本スクリプトの既定値は、Apple M2・16GB（Metal 使用上限 約 12.7GB / 空き 12,123 MiB）で実測して決定したものです。

## 1. 量子化サイズの選定（16GB Mac 前提）

| 量子化 | 本体サイズ | GPU 使用目安 | リポジトリ推奨環境 | 16GB Mac での評価 |
|---|---:|---:|---|---|
| `IQ1_S` | 9.74 GB | 8.94 GB | 12GB GPU / 16GB Mac | 全層 GPU 載せで最速だが 1-bit のため精度低下が大きい（GPQA 62.6%） |
| **`IQ2_XXS`（採用）** | **11.86 GB** | **11.06 GB** | 16GB GPU / 24GB Mac | 既存の Unsloth `UD-IQ2_XXS`（11.88 GB）とほぼ同サイズ。`--fit on` で 4 層分の一部エキスパート（約 1.09 GiB）のみ CPU 退避となり、速度・安定性・品質のバランスが最良 |
| `IQ2_S` | 13.38 GB | 12.58 GB | 16GB GPU / 24GB Mac | 精度は高いが Metal 上限を超え、CPU 退避量が増えて速度・メモリ圧迫が悪化 |
| `Q2_K_XL` | 14.00 GB | 13.20 GB | 16GB GPU / 24GB Mac | 16GB 独立 GPU 向け（システム RAM が別にある前提）。16GB ユニファイドメモリの Mac では約 3.5〜4GB が CPU 退避となりスワップ・速度低下リスクが高い |

## 2. 投機的デコード（`--spec-type`）実測比較

`llama-server` を構成ごとに起動し、`temperature=0`・思考オフ・プロンプトキャッシュ無効で、異なる 3 種類のプロンプト（各 200 トークン生成：解説・Python コード・DB 比較）の平均生成速度と、約 1982 トークンの長文入力処理速度（prefill）を計測しました。

| 構成 | 生成平均 (t/s) | 内訳 (解説 / コード / 比較) | 入力処理 (1982 tok) | ドラフト採用率 | 評価 |
|---|---:|---|---:|---:|---|
| `none` | 18.27 | 18.19 / 18.33 / 18.30 | **184.36 t/s** | — | ベースライン（同一条件 Unsloth は 19.60 t/s） |
| `ngram-mod` | 18.31 | 18.45 / 18.38 / 18.08 | 184.12 t/s | — | 長文入力重視なら有利 |
| `draft-mtp` (`n=2`) | 19.87 | 19.37 / 20.90 / 19.35 | 142.34 t/s | 69.0% (345/500) | `none` 比 +8.8%（同一条件 Unsloth は 18.78 t/s / 63.0%） |
| **`draft-mtp` (`n=3`, 採用)** | **20.07** | **18.88 / 21.33 / 20.01** | 145.59 t/s | **58.2%** (379/651) | **`none` 比 +9.9%、コード生成で最大 21.33 t/s**（同一条件 Unsloth は 15.93 t/s / 47.7%） |

### Unsloth 版検証時との違い
- 既存の `qwen4`（Unsloth 版）検証時は `draft-mtp` が `none` より遅い結果でしたが、**QUASAR-QAT 版には Dec-7 更新版の MTP ヘッドが同梱**されており、M2 16GB 環境でも 58〜69% の高い採用率で明確な高速化（+11〜12%）が確認できました。
- 長文入力の処理速度（prefill）は `ngram-mod`（184.12 t/s）が `draft-mtp`（n=3、145.59 t/s）より約 26% 速いため、長文入力中心の用途では `LLAMA_SPEC_TYPE=ngram-mod` での切替も有効です。

## 3. その他の採用パラメータ

| 項目 | 採用値 | 根拠 |
|---|---|---|
| `--no-mmproj` | デフォルト有効（`LLAMA_MMPROJ=off`） | QUASAR リポジトリ直下に `mmproj`（614MB〜903MB）が同梱されており、指定しないと `-hf` が自動ロードして貴重な Metal メモリを消費するため |
| `--fit on --fit-target 1024` | 有効 | 16GB Mac（空き 12,123 MiB）で約 1 GiB の安全マージンを残しつつ 42 層を自動配置（4 層分のエキスパートのみ CPU 退避） |
| `--load-mode mmap --lazy-mode on` | 有効 | 10.73 GiB の n-gram PLE 表を SSD から必要な行だけオンデマンド読込し、RAM を節約 |
| `-fa on -ctk q8_0 -ctv q8_0` | 有効 | Flash Attention + q8_0 KV キャッシュで 32k コンテキスト時の KV を 425 MiB（+MTP 80 MiB）に圧縮 |
| `-c 32768 -np 1 -t 4` | 既定 | 16GB 機でのメモリ余裕と安定性のバランス |
| `--jinja --reasoning-format deepseek` | 有効 | 思考過程（`reasoning_content`）と最終回答（`content`）を分離。エンドツーエンド動作を確認済み |
| `--temp 1.0 --top-p 0.95 --top-k 20 --min-p 0.0` | 有効 | Qwen4 公式・QUASAR-QAT 推奨サンプリング設定 |

## 4. `llama.cpp` ビルド上の補足

- 既存のソースビルド版 `../llama.cpp` は OpenSSL 開発ヘッダ未検出のため HTTPS 非対応になっており、`-hf` での初回ダウンロードが失敗しました。
- `-DLLAMA_BUILD_LIBRESSL=ON` を付けて再ビルドすることで、Homebrew なしでも `-hf` による Hugging Face からの自動取得が動作することを確認し、`update-llama.sh` にも反映済みです。
