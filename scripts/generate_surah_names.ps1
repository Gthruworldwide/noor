param(
  [string]$FlutterRoot = ''
)

$ErrorActionPreference = 'Stop'

# Dev-only generator. Latin names are copied verbatim from the name_simple field
# of quran.com; no meaning/translation field and no hand-written spelling is used.
$repo = Split-Path -Parent $PSScriptRoot
$sourceUrl = 'https://api.quran.com/api/v4/chapters'
$assetPath = Join-Path $repo 'assets/config/surah_names.json'
$dartPath = Join-Path $repo 'lib/core/surah_names_latin.dart'
$tmp = Join-Path ([System.IO.Path]::GetTempPath()) 'noor-surah-names.json'

& curl.exe -fsSL --max-time 60 -o $tmp $sourceUrl
if ($LASTEXITCODE -ne 0) { throw 'تعذّر جلب قائمة السور؛ لم تُغيَّر أي ملفات.' }

$json = Get-Content -LiteralPath $tmp -Raw -Encoding UTF8 | ConvertFrom-Json
$chapters = @($json.chapters)
if ($chapters.Count -ne 114) { throw 'المصدر لم يُرجع 114 سورة.' }
$total = 0
$expected = 1
foreach ($c in $chapters) {
  if ([int]$c.id -ne $expected) { throw "ترتيب السور غير متوقع عند $expected." }
  $latin = [string]$c.name_simple
  $arabic = [string]$c.name_arabic
  if ([string]::IsNullOrWhiteSpace($latin) -or [string]::IsNullOrWhiteSpace($arabic)) {
    throw "اسم ناقص للسورة $([int]$c.id)."
  }
  $total += [int]$c.verses_count
  $expected++
}
if ($total -ne 6236) { throw "عدد الآيات غير متوقع: $total" }

$generatedAt = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $assetPath) | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)

$asset = [ordered]@{
  source         = $sourceUrl
  field          = 'name_simple'
  generatedAtUtc = $generatedAt
  count          = 114
  totalAyahs     = $total
  surahs         = @($chapters | ForEach-Object {
    [ordered]@{
      number         = [int]$_.id
      name           = [string]$_.name_arabic
      englishName    = [string]$_.name_simple
      ayahCount      = [int]$_.verses_count
      source         = $sourceUrl
      generatedAtUtc = $generatedAt
    }
  })
}
[System.IO.File]::WriteAllText(
  $assetPath,
  ($asset | ConvertTo-Json -Depth 6) + [Environment]::NewLine,
  $utf8NoBom
)

$dart = [System.Text.StringBuilder]::new()
[void]$dart.AppendLine('/// ملف مولّد آليًا — لا تُعدّل يدويًا.')
[void]$dart.AppendLine("/// المصدر: $sourceUrl (حقل name_simple، اسم علم لاتيني لا ترجمة معنى).")
[void]$dart.AppendLine("/// تاريخ التوليد: $generatedAt")
[void]$dart.AppendLine('/// السكربت: scripts/generate_surah_names.ps1')
[void]$dart.AppendLine('/// لا تُقرأ حقول المعنى/الترجمة، ولا تُرسل الأسماء لأي ترجمة آلية.')
[void]$dart.AppendLine()
[void]$dart.AppendLine('library;')
[void]$dart.AppendLine()
[void]$dart.AppendLine("const String kSurahNamesAsset = 'assets/config/surah_names.json';")
[void]$dart.AppendLine("const String kSurahNamesSource = '$sourceUrl';")
[void]$dart.AppendLine("const String kSurahNamesField = 'name_simple';")
[void]$dart.AppendLine("const String kSurahNamesGeneratedAt = '$generatedAt';")
[void]$dart.AppendLine('const int kSurahLatinCount = 114;')
[void]$dart.AppendLine()
[void]$dart.AppendLine('/// الأسماء اللاتينية الـ114 بالترتيب، كما وردت في المصدر.')
[void]$dart.AppendLine('const List<String> kSurahLatinNames = [')
foreach ($c in $chapters) {
  $latin = ([string]$c.name_simple).Replace("'", "\'")
  [void]$dart.AppendLine("  '$latin',")
}
[void]$dart.AppendLine('];')
[void]$dart.AppendLine()
[void]$dart.AppendLine('String surahNameEn(int n) =>')
[void]$dart.AppendLine("    n < 1 || n > kSurahLatinNames.length ? '' : kSurahLatinNames[n - 1];")
[void]$dart.AppendLine()
[System.IO.File]::WriteAllText($dartPath, $dart.ToString(), $utf8NoBom)

$dartExe = if ($FlutterRoot) {
  Join-Path $FlutterRoot 'bin/cache/dart-sdk/bin/dart.exe'
} else {
  'dart'
}
& $dartExe format $dartPath
if ($LASTEXITCODE -ne 0) { throw 'تعذّر تنسيق الملف المولّد.' }

Write-Host "Generated $assetPath"
Write-Host "Generated $dartPath"
