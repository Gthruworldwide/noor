$ErrorActionPreference = 'Stop'

# استخدم SDK متوافقًا مع Flutter 3.50+ عبر المتغيرين الاختياريين:
#   $env:NOOR_FLUTTER = 'C:\path\to\flutter\bin\flutter.bat'
#   $env:NOOR_DART    = 'C:\path\to\flutter\bin\cache\dart-sdk\bin\dart.exe'
$flutter = if ($env:NOOR_FLUTTER) { $env:NOOR_FLUTTER } else { 'flutter' }
$dart = if ($env:NOOR_DART) { $env:NOOR_DART } else { 'dart' }

& $flutter pub get
if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }

& $dart format .
if ($LASTEXITCODE -ne 0) { throw 'dart format failed.' }

& $flutter analyze
if ($LASTEXITCODE -ne 0) { throw 'flutter analyze failed.' }

& $flutter test
if ($LASTEXITCODE -ne 0) { throw 'flutter test failed.' }

Write-Host 'نجحت خطوات التحقق الأساسية.'
