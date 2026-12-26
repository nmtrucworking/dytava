# Dytava — Hướng dẫn cài đặt, chạy và kiểm thử dự án

**Mã tài liệu:** DY-OPS-001  
**Phiên bản:** 1.3 — 27/12/2026<br>
**Repository:** https://github.com/nmtrucworking/dytava  
**Nhánh đối chiếu:** `main`  
**Tình trạng xác minh:** Đã đối chiếu trực tiếp với `package.json`, `mobile/pubspec.yaml`, `mobile/android/app/build.gradle` và báo cáo nghiệm thu thực tế [`QA_RECHECK_2026-12-08.md`](../../test-results/mobile-validation/QA_RECHECK_2026-12-08.md).

> **Phạm vi:** Quy trình ưu tiên của dự án là **Flutter Mobile trên Android Emulator chạy trực tiếp ở macOS Apple Silicon + VS Code**, **không cần cài Android Studio hoặc điện thoại ngoài**. Các phần Pure Dart Core và Web/Express là độc lập.

## 1. Tổng quan kiến trúc chạy

| Thành phần | Đường dẫn | Công nghệ | Lệnh chính | Trạng thái triển khai thực tế |
|---|---|---|---|---|
| Flutter Mobile | `mobile/` | Flutter + Dart (`app.dytava.mobile`) | `flutter run` | **Đã triển khai đầy đủ**: XLSX/CSV/TSV, OCR ML Kit 100% offline có review, UDG 3.1 `Decimal`, SQLite >100k ô (`persistRaw=false`), xuất CSV/JSON/2 PDF Unicode |
| Semantic Core | `packages/excelcompare_core/` | Pure Dart | `dart test` | `SemanticPolicyEngine`, `WebCellEngine` (`Decimal`), `sheet_mapping` (**19/19 PASS**) |
| Web + Express | Gốc repo, `web/`, `server/` | Node.js 24+ + Express 5 + SQLite | `npm run dev` | Ứng dụng Web Zero-Upload (Web Worker), Admin Portal & API (**53/53 PASS**) |
| Tài liệu thiết kế | `docs-dytava/` | Markdown, 30 sơ đồ Mermaid/SVG | Không chạy trực tiếp | Đặc tả PRD/SRS/NFR/SAD/UDG 3.1/ADRs |

**Quan trọng:** Flutter Mobile đã chạy hoàn toàn offline với tệp thực và OCR ảnh thực; Web có pipeline độc lập chạy phía trình duyệt; Mobile không cần khởi động Express server.

### Scope mở rộng và capability thực tế

[Quyết định 12/11/2026](../decisions/ADR_SCOPE_EXPANSION_2026-11-12.md) bổ sung mục tiêu **1 GB/source**, **PDF diff hợp nhất** và **PDF report template Dytava**:
- **Mobile (`app.dytava.mobile`):** Đã hỗ trợ xuất đầy đủ **cả hai loại PDF Unicode**, cổng kiểm soát `1.000.000.000` byte, kiểm tra ZIP bomb `> 200:1` và streaming CSV/TSV; tuy nhiên giải nén XLSX, compare engine và export PDF vẫn materialize trong RAM (chưa xác minh end-to-end 1 GB trên thiết bị).
- **Web:** Giới hạn `10 MiB`/tệp, có CSV/JSON và **PDF Dytava preview/CLI** (`npm run report:render`). Xem [renderer](../specs/report/RENDERER.md).

## 2. Điều kiện tiên quyết

### 2.1. Dùng chung

- Git
- Internet khi cài package và tải Android SDK/Gradle lần đầu
- Terminal và **Visual Studio Code + extension Flutter/Dart**; không cần cài Android Studio.
- Clone **toàn bộ monorepo**, vì `mobile/pubspec.yaml` tham chiếu package ở `../packages/excelcompare_core`

### 2.2. Flutter/Android — macOS Apple Silicon, không Android Studio

- Mac chip ARM64 (kiểm tra `uname -m` ra `arm64`); có dung lượng lưu trữ để tải SDK, system image, Gradle cache và AVD.
- **Flutter SDK** chứa Dart phù hợp `sdk: '>=3.8.0 <4.0.0'` trong `mobile/pubspec.yaml`.
- **VS Code**, các extension **Flutter** và **Dart**; Git và Terminal với zsh.
- **Android SDK Command-line Tools (Mac ARM)** từ Google, **Android SDK Platform-Tools**, **Android Emulator**, **system image ARM64**, và **JDK** tương thích.
- Android trong repo dùng Java source/target 17 (`compileSdk` / `targetSdk` theo Flutter SDK, `minSdk` theo Flutter — nâng tối thiểu `26` khi bật opt-in `dytavaPaddleOcr=true`).
- `flutter doctor -v` phải nhận được Android toolchain. **Dòng cảnh báo riêng `Android Studio (not installed)` có thể chấp nhận** nếu toolchain, licenses, emulator đều hoạt động.
- Repo có cả `mobile/android/` và `mobile/ios/` (iOS thuộc lộ trình P1, release gate hiện hành tập trung vào Android ARM64 P0).

Nguồn cài đặt chính thức: [Command-line Tools](https://developer.android.com/studio#command-line-tools-only), [sdkmanager](https://developer.android.com/tools/sdkmanager), [avdmanager](https://developer.android.com/tools/avdmanager), [Emulator CLI](https://developer.android.com/studio/run/emulator-commandline), [Flutter Android setup](https://docs.flutter.dev/platform-integration/android/setup).

> Google đã giới thiệu giao diện CLI mới `android sdk` / `android emulator`; tài liệu này vẫn sử dụng các lệnh `sdkmanager`, `avdmanager`, `emulator` vì chúng có sẵn trong bộ Android SDK Command-line Tools/Emulator đã lựa chọn và phù hợp với tình huống cài đặt hiện tại.

### 2.3. Web/Express

- **Node.js >= 24.0.0** theo `package.json`.
- npm đi kèm Node 24+.
- Port `3000` khả dụng (hoặc đổi `PORT` và `APP_ORIGIN` nhất quán).

## 3. Tải mã nguồn

Tại terminal:

```bash
git clone https://github.com/nmtrucworking/dytava.git
cd dytava
git status --short
```

Nếu đã clone:

```bash
git pull origin main
```

Chạy các nhóm lệnh bên dưới **tại đúng thư mục**. Không chạy `flutter run` ở thư mục gốc và không chạy `npm run dev` trong `mobile/`.

## 4. Chạy Flutter Mobile bằng VS Code + Android Emulator (không Android Studio)

### 4.1. Kiểm tra môi trường trên Mac

Mở Terminal tích hợp trong VS Code (hoặc Terminal macOS):

```bash
uname -m                 # Máy Apple Silicon: arm64
flutter --version        # Kiểm tra Flutter và Dart SDK
dart --version
java -version            # Kiểm tra JDK hiện có
flutter doctor -v
```

Dùng JDK tương thích Android Gradle Plugin của repo. Nếu máy chưa có JDK phù hợp và đã có Homebrew, có thể cài JDK 17:

```bash
brew install --cask temurin@17
export JAVA_HOME="$(/usr/libexec/java_home -v 17)"
export PATH="$JAVA_HOME/bin:$PATH"
java -version
```

Không cần cài lại JDK chỉ vì có phiên bản mới hơn nếu build hiện tại hoạt động. Nếu muốn cấu hình Flutter dùng đúng JDK vừa chọn: `flutter config --jdk-dir="$JAVA_HOME"`.

### 4.2. Tải và đặt Android SDK Command-line Tools đúng thư mục

Tải **Command line tools only → Mac (ARM)** tại https://developer.android.com/studio#command-line-tools-only. **Không** cần tải Android Studio; trên Apple Silicon không chọn Mac (Intel). Giải nén gói ZIP (tên ZIP có thể thay đổi theo thời điểm) vào `~/Downloads/dytava-sdk-unpack/` để được `~/Downloads/dytava-sdk-unpack/cmdline-tools/bin/sdkmanager`.

**Trường hợp đã xác nhận trong quá trình cài Dytava:** `sdkmanager` nằm ở `~/Downloads/dytava-sdk-unpack/cmdline-tools/bin/sdkmanager`, nhưng `PATH` lại trỏ đến `~/Library/Android/sdk/cmdline-tools/latest/bin`. Cần di chuyển thư mục giải nén vào `latest`:

```bash
SDK="$HOME/Library/Android/sdk"
SOURCE="$HOME/Downloads/dytava-sdk-unpack/cmdline-tools"
DEST="$SDK/cmdline-tools/latest"
mkdir -p "$SDK/cmdline-tools"

if [ -f "$DEST/bin/sdkmanager" ]; then
  echo "Command-line Tools đã nằm đúng thư mục."
elif [ -d "$SOURCE" ] && [ ! -e "$DEST" ]; then
  mv "$SOURCE" "$DEST"
  echo "Đã chuyển Command-line Tools vào SDK."
else
  echo "Chưa tìm được thư mục nguồn phù hợp hoặc latest đang tồn tại nhưng thiếu sdkmanager."
  find "$SDK" "$HOME/Downloads" -name sdkmanager -type f 2>/dev/null
fi
```

Cấu trúc đúng là:

```text
~/Library/Android/sdk/
└── cmdline-tools/
    └── latest/
        ├── bin/sdkmanager
        ├── bin/avdmanager
        ├── lib/
        └── source.properties
```

Tránh tạo nhầm `cmdline-tools/latest/cmdline-tools/bin/`. Không ghi đè/xóa `latest` nếu đã có cài đặt khác; kiểm tra trước.

### 4.3. Thiết lập ANDROID_HOME và PATH (zsh)

```bash
export ANDROID_HOME="$HOME/Library/Android/sdk"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
rehash

# Kiểm tra cả đường dẫn tuyệt đối và lệnh trong PATH
ls -l "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --version
command -v sdkmanager
sdkmanager --version
```

Nếu chạy thành công, lưu cho các Terminal sau bằng một đoạn idempotent:

```bash
touch "$HOME/.zshrc"
if ! grep -q 'Dytava Android SDK CLI' "$HOME/.zshrc"; then
  cat >> "$HOME/.zshrc" <<'EOF'

# Dytava Android SDK CLI
export ANDROID_HOME="$HOME/Library/Android/sdk"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
EOF
fi
source "$HOME/.zshrc"
```

**Chẩn đoán `zsh: command not found: sdkmanager`:**

```bash
find "$HOME/Library/Android/sdk" "$HOME/Downloads" -name sdkmanager -type f 2>/dev/null
echo "$ANDROID_HOME"
command -v sdkmanager
```

Nếu `find` chỉ trả đường dẫn ở Downloads, sửa bố cục thư mục ở mục 4.2; **chỉ sửa PATH không giải quyết được việc file chưa chuyển sang thư mục SDK**. Nếu lệnh đường dẫn tuyệt đối chạy được nhưng lệnh ngắn không chạy, sửa PATH ở mục 4.3.

### 4.4. Cài Android SDK, Emulator và system image ARM64

Sau khi **`sdkmanager --version` chạy được**, thực hiện:

```bash
sdkmanager --sdk_root="$ANDROID_HOME" --install \
  "platform-tools" \
  "emulator" \
  "platforms;android-36" \
  "build-tools;36.0.0" \
  "system-images;android-35;google_apis;arm64-v8a"
```

- `platform-tools`: gồm `adb`.
- `emulator`: chạy Android ảo.
- `platforms;android-36` và `build-tools;36.0.0`: SDK/build tools ban đầu; nếu Flutter/Gradle yêu cầu phiên bản khác, cài thêm bản phù hợp.
- `system-images;android-35;google_apis;arm64-v8a`: Android 15 API 35 phù hợp Mac ARM64.

Nếu báo package không tìm thấy, xem tên package thực tế bằng `sdkmanager --list` trước khi sửa lệnh.

Đọc và chấp nhận giấy phép khi đồng ý:

```bash
sdkmanager --licenses
flutter config --android-sdk "$ANDROID_HOME"
flutter doctor --android-licenses
flutter doctor -v
```

Trường hợp `flutter doctor` chỉ cảnh báo chưa cài **Android Studio**, có thể bỏ qua cảnh báo IDE đó; **không** bỏ qua lỗi Android toolchain/licensing.

### 4.5. Tạo Android Virtual Device (AVD) hoàn toàn bằng terminal

```bash
avdmanager list device
avdmanager list avd
```

Sử dụng cấu hình **Google Pixel 6a tối ưu hiệu năng (`720×1600` HD+ @ `280dpi`, 4 nhân CPU, 3 GB RAM, tăng tốc phần cứng GPU Apple Silicon `hw.gpu.mode=host`)** để giữ nguyên tỷ lệ khung hình chuẩn `20:9` (`411×914 dp`), hiển thị sắc nét nhưng giảm 55% tải điểm ảnh và loại bỏ hiện tượng giật lag do render phần mềm (`SwiftShader`). Nếu `Pixel_6a` chưa tồn tại:

```bash
avdmanager create avd \
  -n Pixel_6a \
  -k "system-images;android-35;google_apis;arm64-v8a" \
  -d "pixel_6a"
```

Cấu hình tối ưu trong `~/.android/avd/Pixel_6a.avd/config.ini`:
- `hw.gpu.enabled=yes` và `hw.gpu.mode=host` (kích hoạt GPU Metal trên chip Apple Silicon thay vì CPU `SwiftShader`)
- `hw.cpu.ncore=4`, `hw.ramSize=3072`, `vm.heapSize=384`
- `hw.lcd.width=720`, `hw.lcd.height=1600`, `hw.lcd.density=280`, `showDeviceFrame=no`

Xác nhận:

```bash
emulator -list-avds
```

Kết quả dự kiến có tên `Pixel_6a`. Không cần điện thoại thật hoặc USB debugging.

### 4.6. Khởi động Emulator và kiểm tra ADB

Mở **Terminal 1**:

```bash
emulator -avd Pixel_6a -gpu host
```

Giữ cửa sổ emulator và tiến trình này mở. Khi Android khởi động, trong **Terminal 2**:

```bash
adb devices
adb shell getprop sys.boot_completed
flutter devices
```

Kỳ vọng `adb devices` hiển thị `emulator-5554   device` (ID có thể khác) và `sys.boot_completed` là `1` sau khi boot hoàn tất.

Nếu màn hình treo/đen và muốn khởi động không tải snapshot (không xóa dữ liệu người dùng):

```bash
emulator -avd Pixel_6a -no-snapshot-load
```

Chỉ chạy lệnh đó sau khi đã dừng instance emulator cũ.

### 4.7. Chạy Dytava bằng VS Code

1. Mở VS Code, cài extension **Flutter** (và **Dart**).
2. **File → Open Folder** → chọn `dytava/mobile`.
3. Clone **toàn bộ** repo, không chỉ thư mục `mobile`, vì `../packages/excelcompare_core` là path dependency.
4. Khi emulator đã chạy, terminal trong `mobile/`:

```bash
flutter pub get
flutter analyze
flutter devices
flutter run
```

Nếu có nhiều thiết bị, dùng `flutter run -d <device-id>` với ID cụ thể từ `flutter devices`, ví dụ `flutter run -d emulator-5554` khi ID này có thực.

Trong VS Code có thể thay thế lệnh chạy bằng **Command Palette → Flutter: Select Device → chọn emulator → F5**. Trong Flutter CLI, `r` là hot reload, `R` hot restart và `q` thoát.

**Không chạy `flutter run` ở thư mục gốc monorepo.** Không cần `npm run dev` để chạy Mobile PoC.

### 4.8. Smoke test, analyze và widget test

Ứng dụng mở Home của **Dytava flow/activity**. Theo [walkthrough](MOBILE_IMPLEMENTATION.md#3-luồng-kiểm-tra-thủ-công):

1. Chọn **So sánh mới (dữ liệu mẫu)**; nhập và xác nhận A/B độc lập.
2. Ghép `id→id`, `amount→amount`; xác nhận mapping, mode, policy và direction.
3. Chạy: mẫu chuẩn có EXACT=5, EQUIVALENT=1, DIFFERENT=1, UNRESOLVED=1, ROW_ADDED=1.
4. Xem raw/canonical/rule ở detail và thử JSON preview. OCR review có nhánh giả lập riêng; không nhận dạng ảnh thật.
5. Diagnostic cũ tại **Mở thử nghiệm so sánh hai giá trị**: `8.5` ↔ `8,5` cho EQUIVALENT.

```bash
flutter analyze
flutter test
```

Chạy lệnh ở `mobile/` (không analyze từ gốc monorepo). Xem thêm [`test-results/mobile-validation/QA_RECHECK_2026-12-08.md`](../../test-results/mobile-validation/QA_RECHECK_2026-12-08.md) cho kết quả kiểm chứng `219/219` mobile tests và `integration_test/ocr_real_image_test.dart` trên Android API 35 offline.

### 4.9. Build và cài APK vào emulator

Tại `mobile/`:

```bash
# Build APK release tách theo kiến trúc ABI (khuyên dùng để tối ưu dung lượng ~27-35 MB/APK)
flutter build apk --release --split-per-abi

# Hoặc build APK release universal (gộp mọi ABI, ~88.3 MB)
flutter build apk --release

# Hoặc build APK debug để phát triển
flutter build apk --debug

# Cài APK lên emulator / thiết bị đang kết nối (ví dụ bản arm64-v8a release trên Mac ARM)
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Các file APK chính sau khi build nằm tại `mobile/build/app/outputs/flutter-apk/`:
- **ARM64 Release (mặc định, `useLegacyPackaging = false`):** `app-arm64-v8a-release.apk` — **`35,55 MB`** (`35.546.019` bytes), `0` byte `.so` trích xuất, **`37,89 MB`** tổng dung lượng sau cài đặt trên Android API 35 ARM64.
- **ARM64 Legacy Compact (tùy chọn `python3 tool/build_compact_apk.py --legacy-compact-apk --max-mb 20`):** **`~18,6 MB`** tải về, nhưng giải nén `.so` nên chiếm **`~55,8 MB`** sau cài đặt.
- Các bản split khác: `app-armeabi-v7a-release.apk`, `app-x86_64-release.apk`, universal `app-release.apk`, hoặc `app-debug.apk`.

Cấu hình `release` trong `mobile/android/app/build.gradle` đã bật R8 code shrinking (`minifyEnabled = true`), resource shrinking (`shrinkResources = true`) kèm `proguard-rules.pro` cho ML Kit OCR & AndroidX Window, và chỉ đóng gói 101 file SVG branding thực sự sử dụng (`flutter_assets` chỉ chiếm `2.67 MB`).

**Định danh gói & Ký phát hành:** `mobile/android/app/build.gradle` sử dụng `namespace` và `applicationId = 'app.dytava.mobile'`. Nếu cung cấp `mobile/android/key.properties` (xem mẫu `mobile/android/key.properties.example`), bản `release` sẽ ký bằng keystore phát hành; nếu không có `key.properties`, Gradle tự động fallback tường minh về `signingConfigs.debug` để phục vụ chạy thử và chấm nghiệm thu đồ án.

### 4.10. Các lần chạy sau (đường tắt)

Không cần cài SDK hay tạo AVD lại:

```bash
# Terminal 1
emulator -avd Pixel_6a

# Terminal 2 — khi emulator đã boot
cd /duong-dan-thuc-te/toi/dytava/mobile
flutter run
```

Thay `/duong-dan-thuc-te/toi/dytava/mobile` bằng thư mục clone thật; không tự giả định repo nằm trong `$HOME/dytava`.

## 5. Chạy Pure Dart Semantic Core

Mở terminal mới tại thư mục gốc:

```bash
cd packages/excelcompare_core
dart pub get
dart analyze
dart test
```

Gói này là **proof of concept** cho một số semantic types (IDENTIFIER, FREE_TEXT, DECIMAL, BOOLEAN, PERCENTAGE), chưa phải implementation đầy đủ của đặc tả Core. Tài liệu nguồn: `packages/excelcompare_core/README.md`.

## 6. Chạy Web và Express Backend

### 6.1. Chuẩn bị môi trường

Từ **thư mục gốc** `dytava/` (không phải `web/`):

```bash
node --version
npm --version
cp .env.example .env
npm ci
```

`npm ci` dùng lockfile của repo, phù hợp cho thiết lập có thể tái lập. Có thể dùng `npm install` khi chủ động cần cập nhật lockfile.

Các giá trị mặc định quan trọng trong `.env.example`:

```dotenv
NODE_ENV=development
HOST=127.0.0.1
PORT=3000
APP_ORIGIN=http://localhost:3000
DATABASE_PATH=./data/dytava.sqlite
TRUST_PROXY=0
SESSION_DAYS=7
HISTORY_RETENTION_DAYS=30
ALLOW_REGISTRATION=true
```

> Không đưa `.env` chứa thông tin bí mật lên Git. Với cấu hình phát triển mặc định, backend sử dụng SQLite tại `data/dytava.sqlite`; thư mục và migrations được tạo/chạy khi server khởi động.

### 6.2. Khởi động development

```bash
npm run dev
```

Script hiện tại chạy `node scripts/build.js && node --watch server/index.js`:
- Biên dịch và sao chép Web assets vào `dist/` **một lần lúc khởi động**.
- Theo dõi thay đổi của tiến trình Node backend; **không nên hiểu là frontend HMR đầy đủ**.
- Mở Web: http://localhost:3000
- Kiểm tra API: http://localhost:3000/api/health

Lệnh xác minh health:

```bash
curl http://127.0.0.1:3000/api/health
```

Phản hồi dự kiến của handler hiện có:

```json
{"status":"ok","version":"1.0.0"}
```

### 6.3. Chạy không có Node watch

```bash
npm run build
npm start
```

Không sử dụng `npm start` trước khi build: `server/index.js` kiểm tra sự tồn tại của `dist/index.html` và sẽ báo lỗi khi file này chưa có.

### 6.4. Tạo tài khoản quản trị

Trong terminal riêng, tại thư mục gốc:

```bash
npm run admin:create
```

Nhập email, tên và mật khẩu **tối thiểu 12 ký tự** theo prompt. Script cũng hỗ trợ `ADMIN_EMAIL`, `ADMIN_NAME`, `ADMIN_PASSWORD` từ environment, nhưng tránh để mật khẩu trong lệnh shell lưu history.

**Không nhầm** giao diện Web quản trị (`/#/admin/...`) với một chức năng Flutter Mobile.

### 6.5. Kiểm thử Web

```bash
npm test
npm run check
```

Để chạy Playwright E2E (cần cài Chromium theo Playwright):

```bash
npx playwright install chromium
npm run test:e2e
```

`npm run test:e2e` sử dụng server kiểm thử ở `127.0.0.1:4317`, khởi động tự động bởi Playwright; không cần chạy `npm run dev` riêng cho quy trình E2E.

## 7. Checklist nghiệm thu môi trường (macOS + VS Code + Emulator)

- [ ] `uname -m` trả về `arm64` (trên Apple Silicon).
- [ ] `flutter --version` có Dart SDK tương thích `>=3.8.0 <4.0.0`.
- [ ] `command -v sdkmanager` trỏ tới `~/Library/Android/sdk/cmdline-tools/latest/bin/sdkmanager`.
- [ ] `sdkmanager --version`, `adb version`, `emulator -version` chạy được.
- [ ] `flutter doctor -v` không còn lỗi Android toolchain/licensing; cảnh báo không cài Android Studio được phân loại riêng.
- [ ] `emulator -list-avds` có `Pixel_6a`; `adb devices` có thiết bị trạng thái `device`.
- [ ] `flutter pub get`, `flutter analyze`, `flutter test` chạy từ `mobile/`.
- [ ] `flutter run` mở được **Dytava flow/activity** trên Android ảo.
- [ ] `flutter build apk --debug` tạo APK; lưu log/ảnh kết quả thực tế.
- [ ] `dart test` chạy được trong `packages/excelcompare_core/` nếu cần kiểm thử Core riêng.
- [ ] Khi cần Web độc lập: Node.js >=24, `npm ci`, `npm run build`, `npm test`, `npm run dev`, `/api/health`.

> Không đánh dấu Đạt trước khi thực thi trên máy và lưu evidence. Không cần cài Android Studio hoặc kết nối điện thoại để hoàn tất các mục Android Emulator.

## 8. Xử lý lỗi thường gặp

| Triệu chứng | Nguyên nhân cần kiểm tra | Hướng xử lý |
|---|---|---|
| `zsh: command not found: sdkmanager` | Công cụ đang trong `Downloads/dytava-sdk-unpack/cmdline-tools/bin` hoặc PATH sai | Di chuyển nguyên thư mục `cmdline-tools` vào `$ANDROID_HOME/cmdline-tools/latest`, sau đó export PATH; xem 4.2–4.3 |
| `ls .../latest/bin/sdkmanager` không tìm thấy | Cài sai cấu trúc `latest` hoặc chưa giải nén | Dùng `find "$HOME/Library/Android/sdk" "$HOME/Downloads" -name sdkmanager -type f`; kiểm tra `latest/bin` không bị lồng thư mục |
| `sdkmanager` có file nhưng không chạy | PATH, quyền chạy hoặc Java runtime | Thử `"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --version`, `ls -l` và `java -version` |
| `flutter: command not found` | Flutter chưa cài hoặc PATH thiếu | Cài Flutter SDK, thêm `flutter/bin` vào PATH |
| `Dart SDK không tương thích` | `mobile/pubspec.yaml` yêu cầu `>=3.8.0 <4.0.0` | Nâng Flutter phù hợp, xác minh `flutter --version` |
| `flutter pub get` không tìm được `excelcompare_core` | Chỉ copy `mobile/` | Clone toàn bộ monorepo, giữ `packages/excelcompare_core/` cạnh `mobile/` |
| `avdmanager` hoặc `emulator` không tìm thấy | Thiếu `cmdline-tools`/`emulator` package hoặc PATH | Chạy `sdkmanager --list`, cài `emulator`, kiểm tra `$ANDROID_HOME/emulator` |
| `No devices found` | Emulator chưa boot hoặc ADB chưa nhận | `emulator -list-avds`, `emulator -avd Pixel_6a`, `adb devices` |
| Emulator màn hình đen | Snapshot/renderer hoặc tăng tốc phần cứng | Đóng emulator cũ rồi thử `emulator -avd Pixel_6a -no-snapshot-load`; đọc log |
| Android/Gradle build fail | JDK, AGP, Gradle, SDK/NDK xung đột | Ghi log `flutter build apk -v`, kiểm tra JDK Gradle, `flutter doctor -v`; không thay version tùy tiện |
| `flutter doctor` báo Android Studio not installed | IDE không cài theo chủ đích | Chấp nhận cảnh báo IDE **nếu** Android toolchain và licenses đầy đủ |
| `npm` báo `EBADENGINE` | Node.js thấp hơn `>=24` | Nâng Node.js 24+ |
| `Chạy npm run build trước khi khởi động.` | Chưa build `dist/index.html` | Từ gốc monorepo chạy `npm run build` |
| `EADDRINUSE` tại port 3000 | Port bị sử dụng | Dừng process trùng hoặc đổi `PORT` và `APP_ORIGIN` đồng bộ |
| `flutter build ios` thất bại | Chưa cấu hình signing/Xcode trên máy build | iOS thuộc lộ trình P1; trên Linux/không có Xcode dùng target Android |

Trước khi dọn cache hoặc reset AVD, sao lưu log. `-wipe-data` sẽ xóa dữ liệu giả lập và không phải lựa chọn xử lý lỗi mặc định.

## 9. Ghi log thực nghiệm cho tiểu luận

Để viết **Chương 4.1 — Môi trường phát triển**, **Chương 4.6 — Đóng gói/triển khai** và **Phụ lục F — Hướng dẫn cài đặt và sử dụng**, ghi lại tối thiểu:

| Bằng chứng | Nội dung cần ghi |
|---|---|
| Cấu hình thiết bị | OS, chip/CPU, RAM, Android API, tên thiết bị hoặc emulator |
| Flutter/Dart | Kết quả `flutter --version`, `dart --version`, `flutter doctor -v` |
| Android build | Kết quả `flutter build apk --debug`, đường dẫn APK và dung lượng |
| Functional demo | Walkthrough fixture, confirmations, summary/detail/preview; không coi là file E2E |
| Kiểm thử tự động | Số test chạy, passed/failed, lệnh và thời điểm |
| Web/API | Node version, URL local, phản hồi `/api/health`, ảnh Web |
| Giới hạn | Chức năng đang chạy thực tế so với chức năng mới ở bản thiết kế |

Đề xuất bố cục phụ lục báo cáo: **F.1 Điều kiện tiên quyết; F.2 Cấu hình Android; F.3 Khởi chạy Flutter; F.4 Khởi chạy Web/API; F.5 Kiểm thử và build APK; F.6 Troubleshooting; F.7 Kết quả và bằng chứng thực nghiệm.**

## 10. Vị trí tài liệu nguồn trong repository

- [`README.md`](https://github.com/nmtrucworking/dytava/blob/main/README.md): giới thiệu dự án và lệnh chạy cơ bản.
- [`package.json`](https://github.com/nmtrucworking/dytava/blob/main/package.json): Node engine và scripts thực tế.
- [`mobile/pubspec.yaml`](https://github.com/nmtrucworking/dytava/blob/main/mobile/pubspec.yaml): Dart SDK, Flutter packages và assets.
- [`mobile/lib/main.dart`](https://github.com/nmtrucworking/dytava/blob/main/mobile/lib/main.dart): entrypoint flow; chi tiết tại implementation guide.
- [`mobile/android/app/build.gradle`](https://github.com/nmtrucworking/dytava/blob/main/mobile/android/app/build.gradle): Android package và signing hiện tại.
- [`server/config.js`](https://github.com/nmtrucworking/dytava/blob/main/server/config.js): cấu hình Web/API.
- [`docs-dytava/README.md`](https://github.com/nmtrucworking/dytava/blob/main/docs-dytava/README.md): chỉ mục tài liệu thiết kế, không thay thế hướng dẫn chạy.
- [`packages/excelcompare_core/README.md`](https://github.com/nmtrucworking/dytava/blob/main/packages/excelcompare_core/README.md): phạm vi Semantic Core PoC.

---

**Vị trí tài liệu:** `docs-dytava/guides/RUN_PROJECT.md`. Trạng thái là hướng dẫn được đối chiếu từ mã nguồn và tài liệu công cụ; chỉ đánh dấu đã kiểm chứng sau khi chạy trên macOS và lưu log/ảnh kết quả.
