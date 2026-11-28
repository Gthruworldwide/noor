param(
  [string]$FlutterRoot = ''
)

$ErrorActionPreference = 'Stop'

# Dev-only generator. Reciter and hadith-book Latin names are copied verbatim from
# their sources; no meaning translation and no hand-written spelling is applied.
$repo = Split-Path -Parent $PSScriptRoot
$reciterUrl = 'https://www.mp3quran.net/api/v3/reciters?language=eng'
$hadithUrl = 'https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions.json'
$dartPath = Join-Path $repo 'lib/core/latin_proper_names.dart'
$tmpReciters = Join-Path ([System.IO.Path]::GetTempPath()) 'noor-reciters-eng.json'
$tmpEditions = Join-Path ([System.IO.Path]::GetTempPath()) 'noor-hadith-editions.json'

& curl.exe -fsSL --max-time 60 -o $tmpReciters $reciterUrl
if ($LASTEXITCODE -ne 0) { throw 'تعذّر جلب أسماء القرّاء؛ لم تُغيَّر أي ملفات.' }
& curl.exe -fsSL --max-time 60 -o $tmpEditions $hadithUrl
if ($LASTEXITCODE -ne 0) { throw 'تعذّر جلب أسماء كتب الحديث؛ لم تُغيَّر أي ملفات.' }

$reciters = Get-Content -LiteralPath $tmpReciters -Raw -Encoding UTF8 | ConvertFrom-Json
$editions = Get-Content -LiteralPath $tmpEditions -Raw -Encoding UTF8 | ConvertFrom-Json
$reciterNames = @($reciters.reciters | ForEach-Object { [string]$_.name } |
  Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique)
$hadithNames = @($editions.PSObject.Properties | ForEach-Object { [string]$_.Value.name } |
  Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique)
if ($reciterNames.Count -lt 1 -or $hadithNames.Count -lt 1) {
  throw 'المصدر لم يُرجع أسماء لاتينية كافية.'
}

$generatedAt = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$dart = [System.Text.StringBuilder]::new()
[void]$dart.AppendLine('/// ملف مولّد آليًا — لا تُعدّل يدويًا.')
[void]$dart.AppendLine("/// القرّاء: $reciterUrl")
[void]$dart.AppendLine("/// كتب الحديث: $hadithUrl")
[void]$dart.AppendLine("/// تاريخ التوليد: $generatedAt")
[void]$dart.AppendLine('/// أسماء علم لاتينية من المصدر؛ لا تُترجم ولا تُكتب يدويًا.')
[void]$dart.AppendLine()
[void]$dart.AppendLine('library;')
[void]$dart.AppendLine()
[void]$dart.AppendLine("const String kReciterNamesSource = '$reciterUrl';")
[void]$dart.AppendLine("const String kHadithNamesSource = '$hadithUrl';")
[void]$dart.AppendLine("const String kProperNamesGeneratedAt = '$generatedAt';")
[void]$dart.AppendLine()
[void]$dart.AppendLine('const List<String> kReciterLatinNames = [')
foreach ($name in $reciterNames) {
  [void]$dart.AppendLine("  '$($name.Replace("'", "\'"))',")
}
[void]$dart.AppendLine('];')
[void]$dart.AppendLine()
[void]$dart.AppendLine('const List<String> kHadithLatinNames = [')
foreach ($name in $hadithNames) {
  [void]$dart.AppendLine("  '$($name.Replace("'", "\'"))',")
}
[void]$dart.AppendLine('];')
[void]$dart.AppendLine()
[System.IO.File]::WriteAllText($dartPath, $dart.ToString(), $utf8NoBom)

$dartExe = if ($FlutterRoot) {
  Join-Path $FlutterRoot 'bin/cache/dart-sdk/bin/dart.exe'
} else {
  'dart'
}
& $dartExe format $dartPath
if ($LASTEXITCODE -ne 0) { throw 'تعذّر تنسيق الملف المولّد.' }

Write-Host "Generated $dartPath ($($reciterNames.Count) reciters, $($hadithNames.Count) hadith books)"
