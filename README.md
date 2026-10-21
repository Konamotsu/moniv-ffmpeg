# MoniV FFmpeg

Windows x64用の、MoniVが使う機能に限定したFFmpeg / ffprobeです。
バイナリ全体はGPL-3.0-or-laterです。各部品の表示は`THIRD-PARTY-LICENSES.txt`に収録します。
このリポジトリのビルド・検証・梱包スクリプトもGPL-3.0-or-laterで提供します。
ライセンス全文は`licenses/FFmpeg-COPYING.GPLv3`を参照してください。

## 現在のビルド

`moniv-ffmpeg-8.0.3-win64-gpl-r1` は、FFmpeg 8.0.3、libvpx 1.17.0、
zlib 1.3.2を使用します。x264は前回と同じコミットを維持しています。
上流タグ、ソースコミット、取得ファイルのSHA-256は`sources.lock.json`にあります。

FFmpegのIAMF解析とswscaleの修正、libvpxのVP9デコードなどの修正を取り込みます。
ネットワーク無効とコーデックの許可リストは維持しています。
libvpx更新には画像の幅・高さの扱いの変更も含まれるため、MoniVの実動画検査を
公開前に実施してください。

## 配布と対応ソース

Releaseごとに、バイナリZIP、対応ソース`-sources.tar.xz`、`SHA256SUMS`をセットで提供します。
対応ソースには、`sources.lock.json`に記載された4部品の取得済みソースアーカイブ、
ビルド・検証・梱包スクリプト、ライセンス、実際の構成・ツールチェーン記録を含みます。
上流ソースにパッチは適用していません。ビルド設定によって有効機能を限定しています。
ソースはバイナリと同じReleaseから、追加料金なくダウンロードできます。

Releaseの配布物を上書きしません。更新時は新しいビルドID・Releaseを作ります。
旧バイナリの提供中は対応ソースも提供し、提供終了後も最低3年間保存する運用とします。
この保管期間は運用方針であり、GPL第6条(d)を一律の3年義務と解釈するものではありません。

## 含まれる機能

- 入力: WebM / Matroska、MP4 / MOV
- デコード: libvpx VP9（透過WebM用）、FFmpeg VP9、H.264
- エンコード: x264（8 bit / 4:2:0）、PNG、rawvideo、wrapped_avframe
- 出力: MP4、PNG（image2）、解析用null、rawvideo
- フィルター: 色・alphaの分離と結合、切り抜き、縮小、bbox、metadata、fpsなど
- 入出力プロトコル: file、pipeのみ

HEVC、VVC、AV1、音声コーデック、ネットワークプロトコルは有効にしていません。
libvpx自体もVP9デコーダーのみの構成です。第三者製DLLを同梱せず、WindowsのシステムDLLを使います。
コーデック構成、DLL依存の実測結果はバイナリ内の`build-info/`にあります。

## ビルド

1. MSYS2 UCRT64を用意します。初回ビルドのパッケージ版はRelease内の
   `build-info/toolchain-packages.txt`に記録します。
2. UCRT64のシェルでビルド用パッケージを導入します。

   ```sh
   pacman -Syu --needed make diffutils patch tar xz perl \
     mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-nasm \
     mingw-w64-ucrt-x86_64-pkgconf mingw-w64-ucrt-x86_64-cmake \
     mingw-w64-ucrt-x86_64-ninja
   ```

3. PowerShell 7で`./prepare-sources.ps1`を実行します。`sources/`に配布済みのアーカイブを
   置けば、上流から再ダウンロードせずにSHA-256検証・展開します。新規の`work/`を使ってください。
4. UCRT64シェルから`bash ./build.sh`を実行します。並列数は`JOBS`で指定できます。
5. PowerShellで`./collect-licenses.ps1 -MsysRoot C:/msys64`、
   `./verify-build.ps1`、`./package.ps1`を実行します。

ツールチェーンの更新で生成バイナリのハッシュは変わる可能性があります。
同一ハッシュの再現を保証するものではありません。生成したZIPのハッシュをアプリ側に固定してください。
MSYS2本体やビルド用ツールはバイナリZIPには含めません。
リンクされるMinGW-w64ランタイムの表示と、libgccのGPLおよびGCC Runtime Library Exceptionも収録します。

## リリース前の確認

`verify-build.ps1`はコーデックの許可リスト、ネットワーク無効、DLL依存を検査します。
それに加え、利用側のMoniVで透過WebMの解析、3解像度変換、PNGアイコン、透かし解析を確認します。
アプリや利用者の動画ファイルは、この公開リポジトリやソースアーカイブに含めません。

コーデック特許の許諾はOSSライセンスと別の問題です。この配布は特許許諾を保証するものではありません。
脆弱性修正や依存関係の更新も新しいビルドとして検証し、ソース一式と合わせて提供します。
