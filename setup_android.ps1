$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  throw "Flutter is not on PATH. Install the Flutter SDK, Android Studio and Android SDK first."
}
flutter create --platforms=android --org com.tryonglass --project-name try_on_glass --no-pub .
if ($LASTEXITCODE -ne 0) { throw "Flutter platform setup failed." }
# Flutter create injects its own Gradle wrapper; older Flutter SDKs may omit it.
if (-not (Test-Path 'android/gradle/wrapper/gradle-wrapper.jar')) {
  $temp = Join-Path ([System.IO.Path]::GetTempPath()) ('try_on_glass_' + [Guid]::NewGuid().ToString('N'))
  try {
    flutter create --platforms=android --org com.tryonglass --project-name try_on_glass --no-pub $temp
    if ($LASTEXITCODE -ne 0) { throw "Wrapper scaffolding failed." }
    foreach ($file in @('gradlew', 'gradlew.bat', 'gradle/wrapper/gradle-wrapper.jar')) {
      Copy-Item (Join-Path "$temp/android" $file) (Join-Path 'android' $file) -Force
    }
  } finally { if (Test-Path $temp) { Remove-Item $temp -Recurse -Force } }
}
flutter pub get
if ($LASTEXITCODE -ne 0) { throw "Dependency installation failed." }
Write-Host "Setup complete. Run flutter analyze, flutter test, then flutter run."
