# MoniV FFmpeg for Live2D

Windows x64 用の FFmpeg と ffprobe です。MoniV の Live2D 編集機能から独立したコマンドとして利用します。もにぶい本体や利用者のモデル・動画は含みません。

## moniv-ffmpeg-9.1-live2d-win64-gpl-r1

- [実行ファイルとライセンスの ZIP](https://github.com/Konamotsu/moniv-ffmpeg/releases/download/moniv-ffmpeg-9.1-live2d-win64-gpl-r1/moniv-ffmpeg-9.1-live2d-win64-gpl-r1.zip)
- [対応するソース一式とビルド手順の tar.xz](https://github.com/Konamotsu/moniv-ffmpeg/releases/download/moniv-ffmpeg-9.1-live2d-win64-gpl-r1/moniv-ffmpeg-9.1-live2d-win64-gpl-r1-sources.tar.xz)
- [配布ファイルの SHA-256](https://github.com/Konamotsu/moniv-ffmpeg/releases/download/moniv-ffmpeg-9.1-live2d-win64-gpl-r1/SHA256SUMS)

FFmpeg の release/9.1 ブランチと x264 を使用しています。採用したソースのコミット、取得先、SHA-256 は `sources.lock.json` に記録しています。上流ソースにパッチは適用していません。

実行ファイル全体およびこのリポジトリのビルド・検証・梱包スクリプトは GPL-3.0-or-later で提供します。ライセンス全文は `licenses/FFmpeg-COPYING.GPLv3`、各部品の表示は `THIRD-PARTY-LICENSES.txt` を参照してください。コーデックの特許に関する許諾は別途ご確認ください。

[同じリリース](https://github.com/Konamotsu/moniv-ffmpeg/releases/tag/moniv-ffmpeg-9.1-live2d-win64-gpl-r1) から対応ソースを無償で取得できます。ソース一式には、両部品の取得済みのソースアーカイブ、ビルド・検証・梱包スクリプト、ライセンス、実際の構成とツールチェーンの記録を収録しています。公開済みの配布物は上書きせず、更新には新しいビルド ID とタグを使います。旧バイナリの提供中は対応ソースも提供し、提供終了後も最低3年間保存する運用とします。

## 対応機能

- rawvideo で透過フレームを受け取り、FFV1 の可逆中間動画を Matroska に保存
- 色とアルファの分離、拡大縮小、横方向への結合
- x264 による H.264 の MP4 出力（8 bit、4:2:0）、H.264 の読み取りと rawvideo 出力による確認
- ローカルファイルとパイプの入出力

音声コーデック、ネットワークプロトコル、HEVC、AV1、VP9 は無効です。FFmpeg が内部で有効にする依存機能を含む構成、DLL の依存関係とビルド環境は両アーカイブの `build-info/` から確認できます。

## 再ビルド

1. Windows x64 で PowerShell 7 と MSYS2 UCRT64 を用意します。UCRT64 シェルでパッケージを導入します。

   ```sh
   pacman -S --needed make diffutils tar xz perl \
     mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-nasm \
     mingw-w64-ucrt-x86_64-pkgconf
   ```

2. 対応ソースを展開し、`sources.lock.json` のあるディレクトリに移動します。PowerShell 7 で `./prepare-sources.ps1` を実行します。`sources/` に同梱されたアーカイブを SHA-256 で検証して展開します。アーカイブがない場合のみ上流から取得します。新規の `work/` を使ってください。
3. 同じ場所で UCRT64 シェルから `bash ./build.sh` を実行します。並列数は `JOBS` で指定できます。
4. PowerShell 7 で `./collect-licenses.ps1 -MsysRoot C:/msys64`、`./verify-build.ps1`、`./package.ps1` を順に実行します。MSYS2 の場所は環境に合わせてください。出力先は `dist/` です。

検証スクリプトでバージョン、コーデック、形式、入出力プロトコル、DLL 依存を確認します。リリース時は利用側で実際の変換、透過、各解像度の出力も確認します。ビルド環境により実行ファイルのハッシュが変わることがあります。ツールチェーン本体はバイナリ ZIP に含めません。MinGW-w64 ランタイムの表示、libgcc の GPL と GCC Runtime Library Exception を収録しています。
