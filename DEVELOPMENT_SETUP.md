# Development setup (Windows 11)

## Tools (already installed on the dev machine; versions used)
| Tool | Version / location |
|---|---|
| Flutter | 3.50.x, `C:\src\flutter` (on PATH) |
| Dart | 3.14.x (bundled) |
| JDK for Android builds | Temurin 17 (`flutter config --jdk-dir "C:\Program Files\Eclipse Adoptium\jdk-17..."`) |
| Android SDK | `%LOCALAPPDATA%\Android\Sdk` (platform-tools, platforms 35/36, build-tools 35.0.0 + 28.0.3), `ANDROID_HOME` set |
| VS Code | install the **Dart** and **Flutter** extensions (Ctrl+Shift+X) |

Check everything: `flutter doctor -v`.

## First run
```bash
flutter pub get
flutter run -d chrome
```
Windows needs **Developer Mode** (symlinks): Win+R → `ms-settings:developers` → turn on.

## Windows "Smart App Control" gotchas
Smart App Control blocks unsigned helper executables. Workarounds used here:
* Code generation: `dart run build_runner build --force-jit` (only needed after editing Drift tables).
* Tests use the system `winsqlite3` (see `hooks` in `pubspec.yaml`).
* Release **web** builds: add `--no-tree-shake-icons`. Debug web runs are fine.

## Running on your phone
1. Phone: Settings → About phone → tap **Build number** 7 times → Developer options → enable **USB debugging**.
2. Connect with USB, accept the RSA prompt on the phone.
3. `flutter devices` should list it, then `flutter run -d <id> --flavor prod`.
4. Or install an APK file directly (see below). On the phone allow "Install unknown apps" for the app you open the file with.

## Building APKs
```bash
flutter build apk --release --flavor prod                          # build/app/outputs/flutter-apk/app-prod-release.apk
flutter build apk --release --flavor demo -t lib/main_demo.dart    # app-demo-release.apk, sample data, id ...smart_savings_challenge.demo
```
Both flavors install side by side. Without `android/key.properties` the APK is **debug-signed** (fine for your phone, **rejected by Play Store**). For a store build see [PLAY_STORE_PREP.md](PLAY_STORE_PREP.md): `flutter build appbundle --release --flavor prod`.

## Database changes
Edit `lib/core/database/tables.dart`, bump `schemaVersion`, add an `if (from < N)` step in `AppDatabase._upgrade`, then:
```bash
dart run build_runner build --force-jit
dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas
```
Prefer adding rows to the key-value `app_settings` table over adding columns.

## Quality gates
`flutter analyze` (must be clean) and `flutter test` (all green) before each commit. Widget-test tips are in `TRACKER.md` ("Test gotchas").
