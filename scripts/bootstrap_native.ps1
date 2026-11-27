$ErrorActionPreference = 'Stop'
$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

if ((Test-Path (Join-Path $ProjectRoot 'android')) -or (Test-Path (Join-Path $ProjectRoot 'ios'))) {
  throw 'مجلد android أو ios موجود بالفعل. لا تعِد إنشاء ملفات المنصات فوق مجلد قائم.'
}

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  throw 'Flutter غير موجود في PATH. ثبّت Flutter 3.50 أو أحدث ثم أعد المحاولة.'
}

$TempRoot = Join-Path $env:TEMP ('noor-native-' + [guid]::NewGuid().ToString())
try {
  flutter create --project-name noor --org com.noor --platforms android,ios $TempRoot
  if ($LASTEXITCODE -ne 0) { throw 'فشل flutter create.' }

  Copy-Item -Path (Join-Path $TempRoot 'android') -Destination $ProjectRoot -Recurse -Force
  Copy-Item -Path (Join-Path $TempRoot 'ios') -Destination $ProjectRoot -Recurse -Force
  Write-Host 'تم إنشاء مجلدي Android وiOS الأساسيين.'
  Write-Host 'الخطوة التالية: flutter pub get ثم flutter analyze.'
  Write-Host 'راجع ملف AGENTS.md لإعداد الأذونات واسم التطبيق.'
}
finally {
  if (Test-Path $TempRoot) { Remove-Item -Path $TempRoot -Recurse -Force }
}
