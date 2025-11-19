# GTP-OSS-20B用 Azure仮想マシン作成

Ollamaを使用して GPT-OSS-20B を実行するための Azure 環境を Bicep で構築します。
cloud-init により、NVIDIAドライバのインストール、Ollamaのセットアップ、モデルのダウンロードまでを自動化しています。

## 20Bのハードウェア要件

GPT-OSS-20B（Ollama版 gpt-oss:20b / MXFP4量子化）を動作させるための要件と、本構成で採用しているAzure VMスペックは以下の通りです。

- GPU VRAM: 最低 16GB
    モデル本体が約14GB消費するため、VRAM 16GB（NVIDIA T4 等）が動作の最低ラインとなります。

- ディスク容量: 30GB 以上
    モデルファイル単体で約14GB、OSやドライバを含めると最低限この程度の空き容量が必要です。

- システムメモリ: 16GB 以上
    OpenAI公式要件に準拠。

## 仮想マシンリソース

| 項目 | 20B 要件 | 選定VM (NC4as_T4_v3) |
| --- | --- | --- |
| GPU VRAM | 16GB 以上 | NVIDIA T4 (16GB) |
| システムメモリ | 16GB 以上 | 28 GiB |
| ストレージ | 30GB 以上 | Standard SSD (30GB) |

## リソース作成手順

1. リソースグループの作成

```
az group create --name rg-oss20b --location japaneast
```

2. デプロイの実行

```
az deployment group create \
  --resource-group rg-oss20b \
  --template-file main.bicep \
  --parameters sshPublicKey="<SSH公開鍵>"
```
