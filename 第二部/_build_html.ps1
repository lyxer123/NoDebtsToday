$ErrorActionPreference = 'Stop'
$dir = 'F:\github\NoDebtsToday\第二部'
$htmlPath = Join-Path $dir '今日无账-第二部.html'
$tocPath = Join-Path $dir '_目录.md'
$refPath = 'F:\github\NoDebtsToday\第一部\今日无账-第一部.html'

# 1) 目录：章号、标题、字数、卷界
$toc = Get-Content -LiteralPath $tocPath -Encoding UTF8
$words = @{}
$titles = @{}
$vols = @()
$curVol = $null
foreach ($line in $toc) {
    if ($line -match '^## 卷(.)\s+(.+)$') {
        $curVol = [pscustomobject]@{ i = 0; name = ('卷' + $matches[1] + ' ' + $matches[2].Trim()); a = 0; b = 0 }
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
$total = ($words.Values | Measure-Object -Sum).Sum

function Convert-Body([string[]]$lines) {
    $sb = New-Object System.Text.StringBuilder
    $cur = New-Object System.Collections.Generic.List[string]
    foreach ($raw in $lines) {
        $l = $raw.TrimEnd()
        if ($l.Trim() -eq '') {
            if ($cur.Count -gt 0) { [void]$sb.Append('<p>' + ($cur -join '') + '</p>'); $cur.Clear() }
            continue
        }
        if ($l -match '^\s*-{3,}\s*$') {
            if ($cur.Count -gt 0) { [void]$sb.Append('<p>' + ($cur -join '') + '</p>'); $cur.Clear() }
            [void]$sb.Append('<hr>')
            continue
        }
        $x = $l.Trim()
        $x = $x.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;')
        $x = [regex]::Replace($x, '\*\*(.+?)\*\*', '<strong>$1</strong>')
        $cur.Add($x)
    }
    if ($cur.Count -gt 0) { [void]$sb.Append('<p>' + ($cur -join '') + '</p>') }
    return $sb.ToString()
}

# 2) 正文
$chaps = @()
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
    $vi = 0
    foreach ($v in $vols) { if ($n -ge $v.a -and $n -le $v.b) { $vi = $v.i } }
    $chaps += [pscustomobject]@{ n = $n; t = $titles[$n]; v = $vi; c = (Convert-Body $body) }
}

# 3) 样式取自第一部阅读页（保持两册一致）
$ref = [System.IO.File]::ReadAllText($refPath, [System.Text.Encoding]::UTF8)
$s0 = $ref.IndexOf('<style>')
$s1 = $ref.IndexOf('</style>') + 8
$style = $ref.Substring($s0, $s1 - $s0)

# 4) 拼装（全静态：正文直接写在 HTML 里，不靠 JS 注入）
$sb = New-Object System.Text.StringBuilder
[void]$sb.Append("<!DOCTYPE html>`n<html lang=`"zh-CN`">`n<head>`n<meta charset=`"UTF-8`">`n<meta name=`"viewport`" content=`"width=device-width, initial-scale=1`">`n<title>今日无账 · 第二部 尘途稚影</title>`n")
[void]$sb.Append($style + "`n</head>`n<body>`n`n")
[void]$sb.Append("<header>`n  <a class=`"btn`" href=`"#toc`">目录</a>`n  <div class=`"brand`">今日无账<em>第二部 · 尘途稚影</em></div>`n  <div class=`"grow`"></div>`n  <button class=`"btn`" id=`"fsDown`">A-</button>`n  <button class=`"btn`" id=`"fsUp`">A+</button>`n  <button class=`"btn`" id=`"theme`">夜</button>`n</header>`n`n")
[void]$sb.Append("<main>`n<div class=`"wrap`" id=`"toc`">`n  <div class=`"hero`">`n    <p>光绪二十一年至宣统二年 · 1895—1910</p>`n    <h1>尘途稚影</h1>`n    <div class=`"rule`"></div>`n    <p>第二部 · 总第八十六至一百五十五章</p>`n    <p>正文 " + [math]::Round($total / 10000, 1) + " 万字</p>`n  </div>`n")

foreach ($v in $vols) {
    [void]$sb.Append("  <div class=`"toc`">`n    <h2>" + $v.name + "</h2>`n    <ol>`n")
    foreach ($c in ($chaps | Where-Object { $_.v -eq $v.i })) {
        [void]$sb.Append('      <li><a href="#c' + $c.n + '"><span class="n">' + $c.n + '</span><span>' + $c.t + '</span></a></li>' + "`n")
    }
    [void]$sb.Append("    </ol>`n  </div>`n")
}
[void]$sb.Append("</div>`n`n")

foreach ($c in $chaps) {
    $volName = ($vols | Where-Object { $_.i -eq $c.v }).name
    $prev = $chaps | Where-Object { $_.n -eq ($c.n - 1) } | Select-Object -First 1
    $next = $chaps | Where-Object { $_.n -eq ($c.n + 1) } | Select-Object -First 1
    [void]$sb.Append('<section class="chap" id="c' + $c.n + '">' + "`n")
    [void]$sb.Append('<div class="chap-head"><div class="kicker">第 ' + $c.n + ' 章 · ' + $volName + '</div><h3 class="ct">' + $c.t + '</h3></div>' + "`n")
    [void]$sb.Append($c.c + "`n")
    [void]$sb.Append('<div class="nav-foot">')
    if ($prev) { [void]$sb.Append('<a class="pg" href="#c' + $prev.n + '">上一章 · ' + $prev.t + '</a>') } else { [void]$sb.Append('<span class="pg"></span>') }
    if ($next) { [void]$sb.Append('<a class="pg" href="#c' + $next.n + '">下一章 · ' + $next.t + '</a>') } else { [void]$sb.Append('<span class="pg"></span>') }
    [void]$sb.Append("</div>`n")
    [void]$sb.Append('<a class="top" href="#toc">回到目录</a>' + "`n</section>`n`n")
}

[void]$sb.Append("<script>`ntry{`nvar fs=parseInt(localStorage.getItem('jrwz2_fs')||'19');`ndocument.documentElement.style.setProperty('--fs',fs+'px');`nfunction apply(){document.documentElement.style.setProperty('--fs',fs+'px');try{localStorage.setItem('jrwz2_fs',fs);}catch(e){}}`ndocument.getElementById('fsUp').onclick=function(){fs=Math.min(26,fs+1);apply();};`ndocument.getElementById('fsDown').onclick=function(){fs=Math.max(15,fs-1);apply();};`nvar tb=document.getElementById('theme');`nfunction th(t){document.documentElement.setAttribute('data-theme',t);tb.textContent=(t==='night'?'纸':'夜');try{localStorage.setItem('jrwz2_theme',t);}catch(e){}}`nth(localStorage.getItem('jrwz2_theme')||'paper');`ntb.onclick=function(){th(document.documentElement.getAttribute('data-theme')==='night'?'paper':'night');};`n}catch(e){}`n</script>`n</body>`n</html>`n")

$enc = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($htmlPath, $sb.ToString(), $enc)
$kb = [math]::Round((Get-Item $htmlPath).Length / 1KB, 0)
"静态页已生成：$($chaps.Count) 章 / $($vols.Count) 卷 / $total 字 / $kb KB"
