$ErrorActionPreference = 'Stop'
$dir = 'F:\github\NoDebtsToday\第二部'
$htmlPath = Join-Path $dir '今日无账-第二部.html'
$tocPath = Join-Path $dir '_目录.md'

$toc = Get-Content -LiteralPath $tocPath -Encoding UTF8
$words = @{}
$titles = @{}
$vols = @()
$curVol = $null
foreach ($line in $toc) {
    if ($line -match '^## 卷(.)\s+(.+)$') {
        $curVol = [pscustomobject]@{ i = 0; name = ('卷' + $matches[1] + ' ' + $matches[2].Trim()); b = 0; a = 0 }
        $vols += $curVol
        continue
    }
    if ($line -match '^- (\d+)\.(.+?)（(\d+) 字）') {
        $n = [int]$matches[1]
        $words[$n] = [int]$matches[3]
        $titles[$n] = $matches[2].Trim()
        if ($curVol) { if ($curVol.a -eq 0) { $curVol.a = $n }; $curVol.b = $n }
    }
}
$idx = 0
foreach ($v in $vols) { $idx++; $v.i = $idx }

function Convert-Body([string[]]$lines) {
    $sb = New-Object System.Text.StringBuilder
    $cur = New-Object System.Collections.Generic.List[string]
    foreach ($raw in $lines) {
        $l = $raw.TrimEnd()
        if ($l.Trim() -eq '') {
            if ($cur.Count -gt 0) {
                $p = ($cur -join '')
                [void]$sb.Append('<p>' + $p + '</p>')
                $cur.Clear()
            }
            continue
        }
        if ($l -match '^-{3,}\s*$') {
            if ($cur.Count -gt 0) {
                $p = ($cur -join '')
                [void]$sb.Append('<p>' + $p + '</p>')
                $cur.Clear()
            }
            [void]$sb.Append('<hr>')
            continue
        }
        $x = $l -replace '^\s*#+\s*', ''
        $x = $x.Replace('&','&amp;').Replace('<','&lt;').Replace('>','&gt;')
        $x = [regex]::Replace($x, '\*\*(.+?)\*\*', '<strong>$1</strong>')
        $cur.Add($x.Trim())
    }
    if ($cur.Count -gt 0) {
        $p = ($cur -join '')
        [void]$sb.Append('<p>' + $p + '</p>')
        $cur.Clear()
    }
    return $sb.ToString()
}

$items = @()
for ($n = 86; $n -le 155; $n++) {
    $f = Get-ChildItem -LiteralPath $dir -Filter ($n.ToString() + '.*.md') | Where-Object { $_.Name -notlike '_*' } | Select-Object -First 1
    if (-not $f) { throw "缺章：$n" }
    $lines = Get-Content -LiteralPath $f.FullName -Encoding UTF8
    $body = @()
    $started = $false
    foreach ($l in $lines) {
        if (-not $started) { if ($l -match '^\s*#\s') { $started = $true }; continue }
        $body += $l
    }
    $title = if ($titles.ContainsKey($n)) { $titles[$n] } else { ($lines[0] -replace '^\s*#\s*\d+\.\s*','').Trim() }
    $vi = 0
    foreach ($v in $vols) { if ($n -ge $v.a -and $n -le $v.b) { $vi = $v.i } }
    $items += [pscustomobject]@{ n = $n; t = $title; v = $vi; c = (Convert-Body $body); words = $words[$n] }
}

$dataJson = ($items | ForEach-Object {
    $c = $_.c -replace '\\','\\\\' -replace '"','\"'
    '{"n":' + $_.n + ',"t":"' + ($_.t -replace '"','\"') + '","v":' + $_.v + ',"c":"' + $c + '","words":' + $_.words + '}'
}) -join ','

$volJson = ($vols | ForEach-Object {
    '{"name":"' + $_.name + '","b":' + $_.b + ',"a":' + $_.a + ',"i":' + $_.i + '}'
}) -join ','

$total = ($items | Measure-Object -Property words -Sum).Sum

$html = [System.IO.File]::ReadAllText($htmlPath, [System.Text.Encoding]::UTF8)
$iData = $html.IndexOf('const DATA')
$iBy = $html.IndexOf('const byN')
$head = $html.Substring(0, $iData)
$tail = $html.Substring($iBy)
$new = $head +
    'const DATA = [' + $dataJson + '];' + "`n" +
    'const VOLS = [' + $volJson + '];' + "`n" +
    'const TOTAL_WORDS = ' + $total + ';' + "`n" +
    $tail

$enc = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($htmlPath, $new, $enc)

"章节数: $($items.Count)  总字数: $total  文件字节: $((Get-Item $htmlPath).Length)"
$items | Where-Object { $_.n -in 86,124,132 } | ForEach-Object { "  第$($_.n)章 $($_.t)：正文 $($_.c.Length) 字符" }
