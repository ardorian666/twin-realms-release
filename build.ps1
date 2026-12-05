$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
function Run-Flutter { & flutter @args; if ($LASTEXITCODE -ne 0) { throw "Flutter failed ($LASTEXITCODE): $args" } }
if (!(Get-Command flutter -ErrorAction SilentlyContinue)) { throw 'Install Flutter SDK and add flutter/bin to PATH first.' }
if (!(Test-Path 'android/gradlew.bat')) {
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('evgendalf_' + [guid]::NewGuid().ToString('N'))
    Run-Flutter create --platforms=android --org com.evgendalf --project-name vpn --no-pub $tmp
    Copy-Item "$tmp/android" . -Recurse -Force
    Remove-Item $tmp -Recurse -Force
}
Copy-Item platform/AndroidManifest.xml android/app/src/main/AndroidManifest.xml -Force
Copy-Item platform/MainActivity.kt android/app/src/main/kotlin/com/evgendalf/vpn/MainActivity.kt -Force
Copy-Item platform/ic_evgendalf.xml android/app/src/main/res/drawable/ic_evgendalf.xml -Force
$gradle='android/app/build.gradle.kts'
if (!(Test-Path $gradle)) { throw 'Expected current Flutter Kotlin DSL Android template.' }
$text=Get-Content $gradle -Raw
$text=$text -replace 'minSdk\s*=\s*flutter.minSdkVersion','minSdk = 29'
Set-Content $gradle $text -Encoding utf8
Run-Flutter pub get
Run-Flutter test
Run-Flutter analyze --no-fatal-infos --no-fatal-warnings
Run-Flutter build apk --debug --target-platform android-arm64
Write-Host 'APK: build/app/outputs/flutter-apk/app-debug.apk'
