# node-red-linedc-stt-kanaria

LINEに音声を送ると、ローカルモデルで文字起こしして返信するLINE Botのハンズオン用テンプレートです。
GitHub Codespaces + Node-REDで動きます。

- 文字起こし: Kanaria v1.0（Parakeet Inc. の日本語音声認識モデル）
- 整形・議事録化: TinySwallow-1.5B-Instruct（Sakana AI、小型LLM）
- 外部AIサービスには音声・テキストを送りません（LINEとCodespacesは経由します）

## はじめ方

1. このリポジトリからCodespacesを作成する（2コア / 8GBでOK、初回はセットアップに数分かかります）
2. LINE DevelopersでMessaging APIチャネルを作成し、チャネルシークレットとチャネルアクセストークンを取得する
3. Node-REDを起動する

   ```bash
   npm run node-red
   ```

4. LINEのWebhook URLに、Codespacesのポート1880のURL + `/webhook` を設定する
5. Node-REDでフローを組む（下記「フローの組み立て」）
6. LINEでBotに音声メッセージを送る

## フローの組み立て

参加者が自分で組む想定です。基本形はこの並びです。

```text
Webhook -> Get Message Content -> template（プロンプト） -> function（コマンド生成） -> exec -> Push Message
```

- templateノード: プロパティを `msg.prompt` にして、整形プロンプトを書く
- functionノード: プロンプトと音声ファイルパスから実行コマンドを組み立てる

  ```javascript
  const prompt = (msg.prompt || '').replace(/'/g, "'\\''");
  msg.payload = `PROMPT='${prompt}' bash scripts/transcribe.sh "${msg.line.filePath}"`;
  return msg;
  ```

- execノード: コマンド欄は空、msg.payloadをコマンドとして実行する
- 議事録化までやる場合は、execの出力から分岐して、議事録プロンプトのtemplate -> function -> exec（format.py） -> Push Message をもう一段つなぐ

## 発展編: LLM整形・議事録化

初期セットアップでは文字起こし（Kanaria）のみ入ります。
LLM（TinySwallow）を使う場合は、追加セットアップを実行してください。

```bash
npm run setup-llm
```

プロンプトはNode-REDのtemplateノードで自由に変更できます。
整形プロンプトを議事録プロンプトに変えると、出力が議事録形式になります。

## ファイル解説

| ファイル | 役割 |
| --- | --- |
| `.devcontainer/devcontainer.json` | Codespacesの環境定義。Node.js 26 + Python 3.12 + GitHub CLI、ポート1880公開、起動時にセットアップ実行 |
| `scripts/setup.sh` | 環境構築。ffmpeg、Python依存、Kanariaモデルのダウンロード。`LLM=1` 指定時はTinySwallowも追加 |
| `scripts/transcribe.sh` | 音声ファイルを受け取り、ffmpegで16kHz wavに変換、50秒ごとに分割してKanariaで文字起こし。`PROMPT` 環境変数があればLLM整形まで行う |
| `scripts/recognize.py` | Kanaria公式の文字起こしサンプル（setup.shが取得） |
| `scripts/format.py` | TinySwallowを実行するだけの部品。標準入力のテキストを、`PROMPT` 環境変数の指示で整形して出力。プロンプト自体はNode-RED側に書く |
| `package.json` | Node-RED起動スクリプトと、LINEノード（node-red-contrib-line-messaging-api）の依存定義 |
| `.node-red/` | Node-REDのユーザーディレクトリ（フロー保存先） |
| `models/` | ダウンロードしたモデル置き場（git管理外） |
| `files/` | LINEから受け取った音声の保存先（git管理外） |

## 注意点

- Kanariaは1発話あたり約60秒までのモデルです。transcribe.shが50秒ごとに分割して処理します
- Codespacesは放置すると自動停止します。ハンズオン開始前に起動しておいてください
- ポート1880の公開範囲がPrivateに戻っている場合は、ポートタブからPublicに変更してください
- チャネルシークレットとアクセストークンはコミットしないでください（`.node-red/flows_cred.json` はgit管理外）

## ライセンス

MIT
