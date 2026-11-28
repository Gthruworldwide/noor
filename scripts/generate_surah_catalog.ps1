param(
  [switch]$RefreshSource,
  [string]$FlutterRoot = ''
)

$ErrorActionPreference = 'Stop'

$repo = Split-Path -Parent $PSScriptRoot
$sourceUrl = 'https://api.alquran.cloud/v1/quran/quran-uthmani'
$rawPath = Join-Path $repo 'assets/quran/quran-uthmani.json'
$catalogPath = Join-Path $repo 'assets/quran/surah_catalog.json'
$dartPath = Join-Path $repo 'lib/core/surah_names.dart'

function Assert-Source([object]$json) {
  if ([int]$json.code -ne 200 -or [string]$json.status -ne 'OK') {
    throw 'مصدر القرآن لم يُرجع حالة سليمة.'
  }
  $surahs = @($json.data.surahs)
  if ($surahs.Count -ne 114) { throw 'مصدر القرآن لم يُرجع 114 سورة.' }
  $total = 0
  foreach ($s in $surahs) { $total += @($s.ayahs).Count }
  if ($total -ne 6236) { throw "عدد الآيات غير متوقع: $total" }
  return ,$surahs
}

if ($RefreshSource) {
  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) 'noor-quran-uthmani.json'
  & curl.exe -fsSL --max-time 90 -o $tmp $sourceUrl
  if ($LASTEXITCODE -ne 0) { throw 'تعذّر جلب المصدر؛ لم تُغيَّر أي ملفات.' }
  $candidate = Get-Content -LiteralPath $tmp -Raw -Encoding UTF8 | ConvertFrom-Json
  Assert-Source $candidate | Out-Null
  Copy-Item -LiteralPath $tmp -Destination $rawPath -Force
}

$rawText = Get-Content -LiteralPath $rawPath -Raw -Encoding UTF8
$json = $rawText | ConvertFrom-Json
$surahs = Assert-Source $json

$generatedAt = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
$sourceFileDate = [System.IO.File]::GetLastWriteTimeUtc($rawPath).ToString('yyyy-MM-ddTHH:mm:ssZ')
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)

$catalog = [ordered]@{
  source            = $sourceUrl
  edition           = [string]$json.data.edition.identifier
  sourceFile        = 'assets/quran/quran-uthmani.json'
  sourceFileDateUtc = $sourceFileDate
  generatedAtUtc    = $generatedAt
  count             = 114
  totalAyahs        = 6236
  surahs            = @($surahs | ForEach-Object {
    [ordered]@{
      number          = [int]$_.number
      name            = [string]$_.name
      ayahCount       = @($_.ayahs).Count
      revelationType  = [string]$_.revelationType
    }
  })
}
$catalogJson = $catalog | ConvertTo-Json -Depth 6
[System.IO.File]::WriteAllText($catalogPath, $catalogJson + [Environment]::NewLine, $utf8NoBom)

$dart = [System.Text.StringBuilder]::new()
[void]$dart.AppendLine('/// ملف مولّد آليًا — لا تُعدّل يدويًا.')
[void]$dart.AppendLine("/// المصدر: $sourceUrl")
[void]$dart.AppendLine("/// تاريخ التوليد: $generatedAt")
[void]$dart.AppendLine('/// السكربت: scripts/generate_surah_catalog.ps1')
[void]$dart.AppendLine('/// الاسم وعدد الآيات ونوع النزول منعكسة كما وردت في الرد الخام للمصدر.')
[void]$dart.AppendLine('/// النص القرآني نفسه لا يُلمس هنا؛ هذا بيانات وصفية للعرض فقط.')
[void]$dart.AppendLine()
[void]$dart.AppendLine('library;')
[void]$dart.AppendLine()
[void]$dart.AppendLine("const String kSurahCatalogAsset = '$('assets/quran/surah_catalog.json')';")
[void]$dart.AppendLine("const String kSurahCatalogSource = '$sourceUrl';")
[void]$dart.AppendLine("const String kSurahCatalogGeneratedAt = '$generatedAt';")
[void]$dart.AppendLine('const int kSurahCount = 114;')
[void]$dart.AppendLine()
[void]$dart.AppendLine('class SurahMeta {')
[void]$dart.AppendLine('  const SurahMeta({')
[void]$dart.AppendLine('    required this.number,')
[void]$dart.AppendLine('    required this.name,')
[void]$dart.AppendLine('    required this.ayahCount,')
[void]$dart.AppendLine('    required this.revelationType,')
[void]$dart.AppendLine('  });')
[void]$dart.AppendLine()
[void]$dart.AppendLine('  final int number;')
[void]$dart.AppendLine('  final String name;')
[void]$dart.AppendLine('  final int ayahCount;')
[void]$dart.AppendLine('  final String revelationType;')
[void]$dart.AppendLine('}')
[void]$dart.AppendLine()
[void]$dart.AppendLine('/// الأسماء الـ114 بالترتيب، جاهزة بلا شبكة حتى لو فشلت مزامنة النص.')
[void]$dart.AppendLine('const List<SurahMeta> kSurahCatalog = [')
foreach ($s in $surahs) {
  $name = ([string]$s.name).Replace("'", "\\'")
  $revelation = ([string]$s.revelationType).Replace("'", "\\'")
  [void]$dart.AppendLine("  SurahMeta(number: $([int]$s.number), name: '$name', ayahCount: $(@($s.ayahs).Count), revelationType: '$revelation'),")
}
[void]$dart.AppendLine('];')
[void]$dart.AppendLine()
[void]$dart.AppendLine('/// لا يُعرض أبدًا «سورة رقم» كبديل؛ النطاق خارج 1..114 يعطي وصفًا عامًا.')
[void]$dart.AppendLine('String surahNameAr(int n) {')
[void]$dart.AppendLine("  if (n < 1 || n > kSurahCatalog.length) return 'اسم السورة غير متاح';")
[void]$dart.AppendLine('  return kSurahCatalog[n - 1].name;')
[void]$dart.AppendLine('}')
[void]$dart.AppendLine()
[void]$dart.AppendLine('int surahAyahCount(int n) =>')
[void]$dart.AppendLine('    n < 1 || n > kSurahCatalog.length ? 0 : kSurahCatalog[n - 1].ayahCount;')
[void]$dart.AppendLine()
[void]$dart.AppendLine('String surahRevelationType(int n) =>')
[void]$dart.AppendLine("    n < 1 || n > kSurahCatalog.length ? '' : kSurahCatalog[n - 1].revelationType;")
[void]$dart.AppendLine()

[System.IO.File]::WriteAllText($dartPath, $dart.ToString(), $utf8NoBom)

Write-Host "Generated $catalogPath"
Write-Host "Generated $dartPath"
if ($FlutterRoot) {
  & (Join-Path $FlutterRoot 'bin/cache/dart-sdk/bin/dart.exe') format $dartPath
}
