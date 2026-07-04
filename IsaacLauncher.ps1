# ============================================================
#  ISAAC MOD LAUNCHER  -  app nativa (WinForms)
#  Motor: disable.it en <juego>\mods.  Portadas reales de mods
#  (cache local; se bajan de Steam una vez si hay internet).
#  Perfiles con foto + descripcion. Vistas configurables.
# ============================================================
#Requires -Version 5
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$ErrorActionPreference = 'Stop'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
$APPID = '250900'

$script:AppData     = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'IsaacLauncher'
$script:ProfilesDir = Join-Path $script:AppData 'profiles'
$script:ThumbDir    = Join-Path $script:AppData 'thumbs'
$script:PpicDir     = Join-Path $script:AppData 'profilepics'
$script:LogFile     = Join-Path $script:AppData 'launcher.log'
foreach ($d in @($script:AppData,$script:ProfilesDir,$script:ThumbDir,$script:PpicDir)) { if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null } }
function Write-Log([string]$m){ try { Add-Content $script:LogFile ("{0}  {1}" -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'),$m) -Encoding UTF8 } catch {} }

# ---------------- DETECCION ----------------
function Get-SteamPath { try { $p=(Get-ItemProperty 'HKCU:\Software\Valve\Steam' -Name SteamPath -EA Stop).SteamPath; if($p){return ($p -replace '/','\')} } catch {}; foreach ($c in @("${env:ProgramFiles(x86)}\Steam","$env:ProgramFiles\Steam")) { if (Test-Path (Join-Path $c 'steam.exe')) { return $c } }; return $null }
function Get-LibraryRoots { $roots=@(); $s=Get-SteamPath; if($s){ $roots+=$s; $vdf=Join-Path $s 'steamapps\libraryfolders.vdf'; if(Test-Path $vdf){ foreach($m in [regex]::Matches((Get-Content $vdf -Raw),'"path"\s*"([^"]+)"')){ $roots+=($m.Groups[1].Value -replace '\\\\','\') } } }; $roots+='D:\SteamLibrary'; $roots | Select-Object -Unique | Where-Object { $_ -and (Test-Path $_) } }
function Get-GameExe { foreach($r in Get-LibraryRoots){ $e=Join-Path $r 'steamapps\common\The Binding of Isaac Rebirth\isaac-ng.exe'; if(Test-Path $e){return $e} }; return $null }
function Get-WorkshopDir { foreach($r in Get-LibraryRoots){ $w=Join-Path $r "steamapps\workshop\content\$APPID"; if(Test-Path $w){return $w} }; return $null }
function Get-ModsDir { $exe=Get-GameExe; if($exe){ return (Join-Path (Split-Path $exe -Parent) 'mods') }; foreach($r in Get-LibraryRoots){ $m=Join-Path $r 'steamapps\common\The Binding of Isaac Rebirth\mods'; if(Test-Path (Split-Path $m -Parent)){return $m} }; return $null }
$script:GameExe=Get-GameExe; $script:WorkshopDir=Get-WorkshopDir; $script:ModsDir=Get-ModsDir
$script:IsaacIcon=$null; if($script:GameExe){ try{ $script:IsaacIcon=([Drawing.Icon]::ExtractAssociatedIcon($script:GameExe)).ToBitmap() }catch{} }

# ---------------- BIBLIOTECA + MOTOR ----------------
function Read-ModMeta([string]$dir){ $meta=Join-Path $dir 'metadata.xml'; $name=Split-Path $dir -Leaf; $mid=$name; $mdir=$name; $desc=''
    if(Test-Path $meta){ try{ [xml]$x=Get-Content $meta -Raw -Encoding UTF8; if($x.metadata.name){$name=([string]$x.metadata.name).Trim()}; if($x.metadata.id){$mid=([string]$x.metadata.id).Trim()}; if($x.metadata.directory){$mdir=([string]$x.metadata.directory).Trim()}; if($x.metadata.description){$desc=([string]$x.metadata.description).Trim()} }catch{} }
    [pscustomobject]@{ Name=$name; Id=$mid; Directory=$mdir; Path=$dir; Description=$desc } }
function Read-Library { $list=New-Object System.Collections.ArrayList
    if($script:ModsDir -and (Test-Path $script:ModsDir)){ foreach($d in Get-ChildItem $script:ModsDir -Directory -EA SilentlyContinue){ $o=Read-ModMeta $d.FullName; $o|Add-Member Source 'installed' -Force; $o|Add-Member Enabled (-not (Test-Path (Join-Path $d.FullName 'disable.it'))) -Force; [void]$list.Add($o) } }
    ,($list | Sort-Object Name) }
function Test-GameRunning { [bool](Get-Process 'isaac-ng' -EA SilentlyContinue) }
function Launch-Game { Start-Process "steam://rungameid/$APPID" }
function Apply-ModSet([string[]]$ids,$library){ if(-not (Test-Path $script:ModsDir)){ throw "No existe carpeta de mods: $script:ModsDir" }
    $want=@{}; foreach($i in $ids){ $want[[string]$i]=$true }; $en=0
    foreach($m in $library){ $flag=Join-Path $m.Path 'disable.it'; if($want.ContainsKey([string]$m.Id)){ if(Test-Path $flag){ Remove-Item $flag -Force }; $en++ } else { if(-not(Test-Path $flag)){ '' | Set-Content $flag -Encoding ASCII } } }
    Write-Log "aplicado: $en activos de $($library.Count)"; return $en }

# ---------------- PERFILES (json + foto + desc) ----------------
function Sanitize([string]$s){ ($s -replace '[\\/:*?"<>|]','_').Trim() }
function Get-ProfileFiles { Get-ChildItem $script:ProfilesDir -Filter *.json -EA SilentlyContinue | Sort-Object LastWriteTime }
function Get-ProfileNames { Get-ProfileFiles | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_.Name) } }
function Get-ProfilePath([string]$n){ Join-Path $script:ProfilesDir "$n.json" }
function Test-ProfileExists([string]$n){ Test-Path (Get-ProfilePath $n) }
function Next-ProfileName { $i=1; while(Test-ProfileExists "Perfil $i"){ $i++ }; return "Perfil $i" }
function Get-PpicPath([string]$n){ foreach($e in 'png','jpg','jpeg','gif','bmp'){ $p=Join-Path $script:PpicDir "$n.$e"; if(Test-Path $p){return $p} }; return $null }
function Remove-PpicAll([string]$n){ foreach($e in 'png','jpg','jpeg','gif','bmp'){ $p=Join-Path $script:PpicDir "$n.$e"; if(Test-Path $p){ Remove-Item $p -Force } } }
function Load-Profile([string]$n){ $f=Get-ProfilePath $n; if(-not(Test-Path $f)){ return $null }; try{ Get-Content $f -Raw -Encoding UTF8 | ConvertFrom-Json }catch{ $null } }
function Save-Profile([string]$name,[string[]]$ids,[string]$desc){ $obj=[ordered]@{ name=$name; ids=@($ids); desc=$desc; saved=(Get-Date).ToString('s') }; $obj|ConvertTo-Json|Set-Content (Get-ProfilePath $name) -Encoding UTF8; Write-Log "guardado '$name' ($(@($ids).Count) mods)" }

# ---------------- THUMBNAILS (cache; Steam una vez) ----------------
function Get-CachedThumbPath([string]$id){ foreach($e in 'jpg','png','jpeg','gif'){ $p=Join-Path $script:ThumbDir "$id.$e"; if(Test-Path $p){return $p} }; return $null }
function Get-LocalImage([string]$modPath,[string]$id){ $dirs=@(); if($modPath -and (Test-Path $modPath)){$dirs+=$modPath}; if($script:WorkshopDir){ $w=Join-Path $script:WorkshopDir $id; if(Test-Path $w){$dirs+=$w} }
    foreach($d in $dirs){ foreach($n in 'preview','thumb','thumbnail','icon','cover','portada','logo'){ $h=Get-ChildItem $d -Recurse -Depth 1 -File -Include "$n*.png","$n*.jpg","$n*.jpeg" -EA SilentlyContinue | Select-Object -First 1; if($h){return $h.FullName} } }; return $null }
function Get-SteamPreviewUrls([string[]]$ids){ $map=@{}; for($off=0;$off -lt $ids.Count;$off+=40){ $chunk=$ids[$off..([Math]::Min($off+39,$ids.Count-1))]; $body=@{ itemcount=$chunk.Count }; for($i=0;$i -lt $chunk.Count;$i++){ $body["publishedfileids[$i]"]=$chunk[$i] }
        try{ $r=Invoke-RestMethod -Method Post -Uri 'https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/' -Body $body -TimeoutSec 15; foreach($d in $r.response.publishedfiledetails){ if($d.preview_url){ $map[[string]$d.publishedfileid]=[string]$d.preview_url } } }catch{ Write-Log "steam api: $($_.Exception.Message)" } }; $map }
function Ensure-Thumbs { $need=@($script:Library | Where-Object { -not (Get-CachedThumbPath $_.Id) }); if(-not $need.Count){ return }
    $steam=@{}; foreach($m in $need){ $lp=Get-LocalImage $m.Path $m.Id; if($lp){ try{ Copy-Item $lp (Join-Path $script:ThumbDir ("{0}{1}" -f $m.Id,[IO.Path]::GetExtension($lp))) -Force }catch{} } else { $steam[$m.Id]=$true } }
    $ids=@($steam.Keys); if($ids.Count){ $urls=Get-SteamPreviewUrls $ids; if($urls.Count){ $pool=[runspacefactory]::CreateRunspacePool(1,8); $pool.Open(); $jobs=@()
        foreach($id in $urls.Keys){ $dest=Join-Path $script:ThumbDir "$id.jpg"; $ps=[powershell]::Create(); $ps.RunspacePool=$pool; [void]$ps.AddScript({ param($u,$d) try{ [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; (New-Object System.Net.WebClient).DownloadFile($u,$d) }catch{} }).AddArgument($urls[$id]).AddArgument($dest); $jobs+=@{ps=$ps;h=$ps.BeginInvoke()} }
        foreach($j in $jobs){ try{ $j.ps.EndInvoke($j.h) }catch{}; $j.ps.Dispose() }; $pool.Close() } }
    Write-Log "thumbs procesados $($need.Count)" }

# ---------------- IMAGENES WinForms ----------------
$script:TilePalette = @(
    [Drawing.Color]::FromArgb(198,64,54),[Drawing.Color]::FromArgb(203,132,53),[Drawing.Color]::FromArgb(180,168,54),
    [Drawing.Color]::FromArgb(96,168,74),[Drawing.Color]::FromArgb(58,164,140),[Drawing.Color]::FromArgb(56,138,196),
    [Drawing.Color]::FromArgb(84,104,204),[Drawing.Color]::FromArgb(130,84,196),[Drawing.Color]::FromArgb(176,74,158),
    [Drawing.Color]::FromArgb(196,72,120),[Drawing.Color]::FromArgb(90,110,130),[Drawing.Color]::FromArgb(150,110,70) )
function Get-TileColor([string]$key){ $h=0; foreach($c in $key.ToCharArray()){ $h=$h*31+[int]$c }; $script:TilePalette[[Math]::Abs($h)%$script:TilePalette.Count] }
function Get-Initials([string]$n){ $c=($n -replace '[^A-Za-z0-9 ]','').Trim(); if($c.Length -ge 2){ $c.Substring(0,2).ToUpper() } elseif($c.Length -ge 1){ $c.Substring(0,1).ToUpper() } else { '#' } }
function New-TileBmp([string]$name,[string]$key,[int]$sz,[bool]$round){
    $bmp=New-Object Drawing.Bitmap $sz,$sz; $g=[Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode='AntiAlias'; $g.TextRenderingHint='AntiAliasGridFit'
    $col=Get-TileColor $key; $br=New-Object Drawing.SolidBrush $col
    if($round){ $g.FillEllipse($br,0,0,$sz-1,$sz-1) } else { $g.FillRectangle($br,0,0,$sz,$sz) }; $br.Dispose()
    $fnt=New-Object Drawing.Font('Segoe UI Semibold',[float]($sz*0.32),[Drawing.FontStyle]::Bold); $sf=New-Object Drawing.StringFormat; $sf.Alignment='Center'; $sf.LineAlignment='Center'
    $wb=New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(240,255,255,255)); $g.DrawString((Get-Initials $name),$fnt,$wb,(New-Object Drawing.RectangleF(0,0,$sz,$sz)),$sf)
    $wb.Dispose(); $fnt.Dispose(); $g.Dispose(); return $bmp }
function Load-FitBmp([string]$path,[int]$sz,[bool]$round){ try{
    $img=[Drawing.Image]::FromFile($path); $bmp=New-Object Drawing.Bitmap $sz,$sz; $g=[Drawing.Graphics]::FromImage($bmp); $g.InterpolationMode='HighQualityBicubic'; $g.SmoothingMode='AntiAlias'
    if($round){ $gp=New-Object Drawing.Drawing2D.GraphicsPath; $gp.AddEllipse(0,0,$sz,$sz); $g.SetClip($gp) }
    $scale=[Math]::Max($sz/$img.Width,$sz/$img.Height); $w=[int]($img.Width*$scale); $h=[int]($img.Height*$scale); $g.DrawImage($img,[int](($sz-$w)/2),[int](($sz-$h)/2),$w,$h)
    $g.Dispose(); $img.Dispose(); return $bmp }catch{ return $null } }
function Get-ModBmp([string]$id,[string]$name,[int]$sz){ $tp=Get-CachedThumbPath $id; if(-not $tp){ $tp=Get-LocalImage (Join-Path $script:ModsDir "") $id }; $b=$null; if($tp){ $b=Load-FitBmp $tp $sz $false }; if(-not $b){ $b=New-TileBmp $name $id $sz $false }; return $b }
function New-IsaacRound([int]$sz){ $b=New-Object Drawing.Bitmap $sz,$sz; $g=[Drawing.Graphics]::FromImage($b); $g.SmoothingMode='AntiAlias'; $g.InterpolationMode='HighQualityBicubic'
    $gp=New-Object Drawing.Drawing2D.GraphicsPath; $gp.AddEllipse(0,0,$sz,$sz); $g.SetClip($gp); $g.Clear([Drawing.Color]::FromArgb(44,45,54))
    if($script:IsaacIcon){ $pad=[int]($sz*0.10); $g.DrawImage($script:IsaacIcon,$pad,$pad,($sz-2*$pad),($sz-2*$pad)) }; $g.Dispose(); return $b }
function Get-ProfileBmp([string]$name,[int]$sz){ $pp=Get-PpicPath $name; $b=$null; if($pp){ $b=Load-FitBmp $pp $sz $true }; if(-not $b){ if($script:IsaacIcon){ $b=New-IsaacRound $sz } else { $b=New-TileBmp $name $name $sz $true } }; return $b }

# ============================================================
#  UI
# ============================================================
$C=@{ Bg=[Drawing.Color]::FromArgb(20,20,25); Panel=[Drawing.Color]::FromArgb(26,27,33); Card=[Drawing.Color]::FromArgb(36,37,46)
    Accent=[Drawing.Color]::FromArgb(224,72,60); AccentH=[Drawing.Color]::FromArgb(255,90,77); Text=[Drawing.Color]::FromArgb(238,240,244)
    Muted=[Drawing.Color]::FromArgb(154,156,168); Line=[Drawing.Color]::FromArgb(51,52,61); Good=[Drawing.Color]::FromArgb(99,214,138) }
$F=@{ H1=New-Object Drawing.Font('Segoe UI Semibold',15,[Drawing.FontStyle]::Bold); H2=New-Object Drawing.Font('Segoe UI Semibold',10.5,[Drawing.FontStyle]::Bold)
    Body=New-Object Drawing.Font('Segoe UI',9.5); Small=New-Object Drawing.Font('Segoe UI',8.5); Btn=New-Object Drawing.Font('Segoe UI Semibold',11,[Drawing.FontStyle]::Bold) }

$script:Library=Read-Library
$script:Checked=New-Object System.Collections.Generic.HashSet[string]
$script:Active=$null
$script:Suppress=$false
$script:ViewMode='grid'     # grid | list
$script:ShowNames=$true
$script:ShowEstado=$true
$script:ShowId=$true

$form=New-Object Windows.Forms.Form; $form.Text='Isaac Mod Launcher'; $form.Size=New-Object Drawing.Size(1120,720)
$form.MinimumSize=New-Object Drawing.Size(940,600); $form.StartPosition='CenterScreen'; $form.BackColor=$C.Bg; $form.Font=$F.Body; $form.ForeColor=$C.Text

# ---- image lists ----
$img96=New-Object Windows.Forms.ImageList; $img96.ImageSize=New-Object Drawing.Size(96,96); $img96.ColorDepth='Depth32Bit'
$img40=New-Object Windows.Forms.ImageList; $img40.ImageSize=New-Object Drawing.Size(40,40); $img40.ColorDepth='Depth32Bit'
$imgProf=New-Object Windows.Forms.ImageList; $imgProf.ImageSize=New-Object Drawing.Size(52,52); $imgProf.ColorDepth='Depth32Bit'

# ============ TOP BAR (botones arriba) ============
$top=New-Object Windows.Forms.Panel; $top.Dock='Top'; $top.Height=58; $top.BackColor=$C.Panel; $form.Controls.Add($top)
$logo=New-Object Windows.Forms.Label; $logo.Text='  ISAAC MOD LAUNCHER'; $logo.Font=$F.H1; $logo.ForeColor=$C.Text; $logo.AutoSize=$true; $logo.Location=New-Object Drawing.Point(14,16); $top.Controls.Add($logo)
$search=New-Object Windows.Forms.TextBox; $search.BorderStyle='FixedSingle'; $search.BackColor=$C.Card; $search.ForeColor=$C.Muted; $search.Font=$F.Body; $search.Width=220; $search.Text='Buscar mod...'; $top.Controls.Add($search)
# segmented vista
$segG=New-Object Windows.Forms.Button; $segG.Text='Img+Nombre'; $segI=New-Object Windows.Forms.Button; $segI.Text='Solo imagen'; $segN=New-Object Windows.Forms.Button; $segN.Text='Solo nombre'
$chEstado=New-Object Windows.Forms.Button; $chEstado.Text='Estado'; $chId=New-Object Windows.Forms.Button; $chId.Text='ID'
$btnRefresh=New-Object Windows.Forms.Button; $btnRefresh.Text='Actualizar'
foreach($b in @($segG,$segI,$segN,$chEstado,$chId,$btnRefresh)){ $b.FlatStyle='Flat'; $b.FlatAppearance.BorderColor=$C.Line; $b.FlatAppearance.BorderSize=1; $b.BackColor=$C.Card; $b.ForeColor=$C.Text; $b.Font=$F.Small; $b.Height=30 }
$top.Controls.Add($btnRefresh)
$sub=New-Object Windows.Forms.Panel; $sub.Dock='Top'; $sub.Height=44; $sub.BackColor=$C.Bg; $form.Controls.Add($sub)
$lblView=New-Object Windows.Forms.Label; $lblView.Text='Vista:'; $lblView.ForeColor=$C.Muted; $lblView.Font=$F.Small; $lblView.AutoSize=$true; $lblView.Location=New-Object Drawing.Point(16,14); $sub.Controls.Add($lblView)
foreach($b in @($segG,$segI,$segN,$chEstado,$chId)){ $sub.Controls.Add($b) }
$btnWork=New-Object Windows.Forms.Button; $btnWork.Text='+ Steam Workshop'; $btnHelp=New-Object Windows.Forms.Button; $btnHelp.Text='?  Como funciona'
foreach($b in @($btnWork,$btnHelp)){ $b.FlatStyle='Flat'; $b.FlatAppearance.BorderColor=$C.Line; $b.FlatAppearance.BorderSize=1; $b.BackColor=$C.Card; $b.ForeColor=$C.Text; $b.Font=$F.Small; $b.Height=30; $sub.Controls.Add($b) }
$btnPlay=New-Object Windows.Forms.Button; $btnPlay.Text='JUGAR'; $btnPlay.FlatStyle='Flat'; $btnPlay.FlatAppearance.BorderSize=0; $btnPlay.BackColor=$C.Accent; $btnPlay.ForeColor=[Drawing.Color]::White; $btnPlay.Font=$F.Btn; $btnPlay.Height=36; $btnPlay.Width=120; $btnPlay.Visible=$false
$btnPlay.Add_MouseEnter({ $btnPlay.BackColor=$C.AccentH }); $btnPlay.Add_MouseLeave({ $btnPlay.BackColor=$C.Accent }); $top.Controls.Add($btnPlay)

# ============ SIDEBAR (perfiles) ============
$side=New-Object Windows.Forms.Panel; $side.Dock='Left'; $side.Width=270; $side.BackColor=$C.Panel; $form.Controls.Add($side)
$lblP=New-Object Windows.Forms.Label; $lblP.Text='PERFILES'; $lblP.Font=$F.H2; $lblP.ForeColor=$C.Muted; $lblP.AutoSize=$true; $lblP.Location=New-Object Drawing.Point(16,14); $side.Controls.Add($lblP)
$btnNew=New-Object Windows.Forms.Button; $btnNew.Text='+ Nuevo'; $btnNew.FlatStyle='Flat'; $btnNew.FlatAppearance.BorderSize=0; $btnNew.BackColor=$C.Accent; $btnNew.ForeColor='White'; $btnNew.Font=$F.Small; $btnNew.Size=New-Object Drawing.Size(76,26); $side.Controls.Add($btnNew)
$lvProf=New-Object Windows.Forms.ListView; $lvProf.View='Details'; $lvProf.HeaderStyle='None'; $lvProf.FullRowSelect=$true; $lvProf.MultiSelect=$false; $lvProf.BorderStyle='None'; $lvProf.BackColor=$C.Panel; $lvProf.ForeColor=$C.Text; $lvProf.Font=$F.Body; $lvProf.SmallImageList=$imgProf; [void]$lvProf.Columns.Add('p',999); $side.Controls.Add($lvProf)
$lblDesc=New-Object Windows.Forms.Label; $lblDesc.Font=$F.Small; $lblDesc.ForeColor=$C.Muted; $lblDesc.AutoEllipsis=$true; $side.Controls.Add($lblDesc)
$btnEdit=New-Object Windows.Forms.Button; $btnEdit.Text='Editar'; $btnDel=New-Object Windows.Forms.Button; $btnDel.Text='Borrar'
foreach($b in @($btnEdit,$btnDel)){ $b.FlatStyle='Flat'; $b.FlatAppearance.BorderColor=$C.Line; $b.FlatAppearance.BorderSize=1; $b.BackColor=$C.Card; $b.ForeColor=$C.Text; $b.Font=$F.Small; $b.Height=30; $side.Controls.Add($b) }

# ============ MAIN (grilla de mods) ============
$lv=New-Object Windows.Forms.ListView; $lv.Dock='Fill'; $lv.CheckBoxes=$true; $lv.BorderStyle='None'; $lv.BackColor=$C.Bg; $lv.ForeColor=$C.Text; $lv.Font=$F.Body
$lv.View='LargeIcon'; $lv.LargeImageList=$img96; $lv.SmallImageList=$img40; $lv.MultiSelect=$false
[void]$lv.Columns.Add('Mod',360); [void]$lv.Columns.Add('Estado',80); [void]$lv.Columns.Add('ID',130)
$mainWrap=New-Object Windows.Forms.Panel; $mainWrap.Dock='Fill'; $mainWrap.BackColor=$C.Bg; $mainWrap.Padding=New-Object Windows.Forms.Padding(10,8,10,4); $form.Controls.Add($mainWrap); $mainWrap.BringToFront()
# panel de detalle (que hace el mod)
$detail=New-Object Windows.Forms.Panel; $detail.Dock='Bottom'; $detail.Height=100; $detail.BackColor=$C.Panel; $detail.Padding=New-Object Windows.Forms.Padding(14,10,14,10)
$detName=New-Object Windows.Forms.Label; $detName.Dock='Top'; $detName.Height=24; $detName.Font=$F.H2; $detName.ForeColor=$C.Text; $detName.Text='Clic en un mod para ver que hace'
$btnModSteam=New-Object Windows.Forms.Button; $btnModSteam.Dock='Right'; $btnModSteam.Width=150; $btnModSteam.Text='Ver en Steam'; $btnModSteam.FlatStyle='Flat'; $btnModSteam.FlatAppearance.BorderColor=$C.Line; $btnModSteam.BackColor=$C.Card; $btnModSteam.ForeColor=$C.Text; $btnModSteam.Font=$F.Small; $btnModSteam.Visible=$false
$detDesc=New-Object Windows.Forms.Label; $detDesc.Dock='Fill'; $detDesc.Font=$F.Small; $detDesc.ForeColor=$C.Muted; $detDesc.Text=''
$detail.Controls.Add($detName); $detail.Controls.Add($btnModSteam); $detail.Controls.Add($detDesc)
$mainWrap.Controls.Add($detail)
$mainWrap.Controls.Add($lv)
$lblStatus=New-Object Windows.Forms.Label; $lblStatus.Dock='Bottom'; $lblStatus.Height=22; $lblStatus.ForeColor=$C.Muted; $lblStatus.Font=$F.Small; $lblStatus.TextAlign='MiddleLeft'; $form.Controls.Add($lblStatus)

# ---------------- LAYOUT ----------------
function Do-Layout {
    $tw=$top.ClientSize.Width
    $btnPlay.Location=New-Object Drawing.Point(($tw-$btnPlay.Width-14),11)
    $btnRefresh.Width=92; $search.Width=230
    $btnRefresh.Location=New-Object Drawing.Point(($tw-$btnPlay.Width-14-$btnRefresh.Width-10),14)
    $search.Location=New-Object Drawing.Point(($btnRefresh.Left-$search.Width-10),14)
    $x=60
    foreach($b in @($segG,$segI,$segN)){ $b.Width=[Math]::Max(76,$b.PreferredSize.Width+16); $b.Location=New-Object Drawing.Point($x,7); $x+=($b.Width+4) }
    $x+=16
    foreach($b in @($chEstado,$chId)){ $b.Width=[Math]::Max(56,$b.PreferredSize.Width+16); $b.Location=New-Object Drawing.Point($x,7); $x+=($b.Width+4) }
    $subw=$sub.ClientSize.Width
    $btnHelp.Width=[Math]::Max(120,$btnHelp.PreferredSize.Width+14); $btnHelp.Location=New-Object Drawing.Point(($subw-$btnHelp.Width-14),7)
    $btnWork.Width=[Math]::Max(120,$btnWork.PreferredSize.Width+14); $btnWork.Location=New-Object Drawing.Point(($btnHelp.Left-$btnWork.Width-8),7)
    $sw=$side.ClientSize.Width
    $btnNew.Location=New-Object Drawing.Point(($sw-$btnNew.Width-14),12)
    $lvProf.Location=New-Object Drawing.Point(10,44); $lvProf.Size=New-Object Drawing.Size(($sw-20),($side.ClientSize.Height-44-56-40))
    $lvProf.Columns[0].Width=$lvProf.Width-4
    $lblDesc.Location=New-Object Drawing.Point(12,($lvProf.Bottom+6)); $lblDesc.Size=New-Object Drawing.Size(($sw-24),34)
    $bw=[int](($sw-20-8)/2); $btnEdit.SetBounds(10,($side.ClientSize.Height-40),$bw,30); $btnDel.SetBounds((14+$bw),($side.ClientSize.Height-40),$bw,30)
}
$form.Add_Shown({ try { Do-Layout; Update-Play } catch { Write-Log "SHOWN ERR: $($_.Exception.Message)" } }); $top.Add_Resize({ try{ Do-Layout }catch{} }); $side.Add_Resize({ try{ Do-Layout }catch{} }); $sub.Add_Resize({ try{ Do-Layout }catch{} })

# ---------------- RENDER ----------------
function Update-SegStyles { foreach($x in @(@($segG,($script:ViewMode -eq 'grid' -and $script:ShowNames)),@($segI,($script:ViewMode -eq 'grid' -and -not $script:ShowNames)),@($segN,($script:ViewMode -eq 'list')),@($chEstado,$script:ShowEstado),@($chId,$script:ShowId))){
    $b=$x[0]; if($x[1]){ $b.BackColor=$C.Accent; $b.ForeColor='White'; $b.FlatAppearance.BorderColor=$C.Accent } else { $b.BackColor=$C.Card; $b.ForeColor=$C.Text; $b.FlatAppearance.BorderColor=$C.Line } } }
function Update-Play { $btnPlay.Visible=[bool]$script:Active; $sel=if($script:Active){"Editando: $script:Active  -  $($script:Checked.Count) mods (auto-guardado)"}else{"Elegi o crea un perfil para empezar"}; $lblDesc.Text=$sel }
function Build-ModImages { foreach($m in $script:Library){ if(-not $img96.Images.ContainsKey($m.Id)){ $img96.Images.Add($m.Id,(Get-ModBmp $m.Id $m.Name 96)) }; if(-not $img40.Images.ContainsKey($m.Id)){ $img40.Images.Add($m.Id,(Get-ModBmp $m.Id $m.Name 40)) } } }
function Render-Mods {
    $prev=$script:Suppress; $script:Suppress=$true
    $q=$search.Text; if($q -eq 'Buscar mod...'){ $q='' }; $q=$q.Trim().ToLower()
    $lv.BeginUpdate(); $lv.Items.Clear()
    if($script:ViewMode -eq 'grid'){ $lv.View='LargeIcon' } else { $lv.View='Details' }
    foreach($m in $script:Library){
        if($q -and ($m.Name.ToLower() -notlike "*$q*") -and ($m.Id -notlike "*$q*")){ continue }
        $it=New-Object Windows.Forms.ListViewItem
        $it.ImageKey=$m.Id; $it.Tag=$m.Id; $it.Checked=$script:Checked.Contains($m.Id)
        if($script:ViewMode -eq 'grid'){ $it.Text=$(if($script:ShowNames){$m.Name}else{''}) }
        else { $it.Text=$m.Name; if($script:ShowEstado){ [void]$it.SubItems.Add($(if($script:Checked.Contains($m.Id)){'ON'}else{'off'})) }; if($script:ShowId){ [void]$it.SubItems.Add($m.Id) } }
        [void]$lv.Items.Add($it)
    }
    # columnas segun toggles (list)
    $lv.Columns.Clear()
    if($script:ViewMode -eq 'list'){ [void]$lv.Columns.Add('Mod',[Math]::Max(300,$lv.ClientSize.Width-230)); if($script:ShowEstado){[void]$lv.Columns.Add('Estado',80)}; if($script:ShowId){[void]$lv.Columns.Add('ID',130)} }
    $lv.EndUpdate(); $script:Suppress=$prev
    Update-Play
}
function Refresh-Profiles {
    $prev=$script:Suppress; $script:Suppress=$true
    $imgProf.Images.Clear(); $lvProf.Items.Clear()
    foreach($n in Get-ProfileNames){ $imgProf.Images.Add($n,(Get-ProfileBmp $n 52)); $p=Load-Profile $n; $cnt=if($p){@($p.ids).Count}else{0}
        $it=New-Object Windows.Forms.ListViewItem("  $n`n  $cnt mods"); $it.ImageKey=$n; $it.Tag=$n; [void]$lvProf.Items.Add($it) }
    if($script:Active){ foreach($it in $lvProf.Items){ if($it.Tag -eq $script:Active){ $it.Selected=$true } } }
    $script:Suppress=$prev
}

# ---------------- PERFIL activo ----------------
function Select-Profile([string]$name){ $script:Suppress=$true; $script:Active=$name; $script:Checked.Clear(); $p=Load-Profile $name; if($p){ foreach($id in $p.ids){ [void]$script:Checked.Add([string]$id) } }
    $d=if($p -and $p.desc){[string]$p.desc}else{''}; $script:Suppress=$false; Render-Mods; Update-Play; if($d){ $lblDesc.Text=$d } }
function Persist-Active { if($script:Active){ try{ $p=Load-Profile $script:Active; $desc=if($p -and $p.desc){[string]$p.desc}else{''}; Save-Profile $script:Active @($script:Checked) $desc }catch{ Write-Log "persist err: $($_.Exception.Message)" } } }

# ---------------- EVENTOS ----------------
$search.Add_Enter({ if($search.Text -eq 'Buscar mod...'){ $search.Text=''; $search.ForeColor=$C.Text } })
$search.Add_Leave({ if([string]::IsNullOrWhiteSpace($search.Text)){ $search.Text='Buscar mod...'; $search.ForeColor=$C.Muted } })
$search.Add_TextChanged({ if($search.Focused){ Render-Mods } })
$lv.Add_ItemCheck({ param($s,$e) $id=$lv.Items[$e.Index].Tag; if($e.NewValue -eq 'Checked'){ [void]$script:Checked.Add($id) } else { [void]$script:Checked.Remove($id) }
    if(-not $script:Suppress){ if(-not $script:Active){ $n=Next-ProfileName; Save-Profile $n @($script:Checked) ''; $script:Active=$n; Refresh-Profiles } else { Persist-Active }; $form.BeginInvoke([Action]{ Update-Play })|Out-Null } })
$segG.Add_Click({ $script:ViewMode='grid'; $script:ShowNames=$true; Update-SegStyles; Render-Mods })
$segI.Add_Click({ $script:ViewMode='grid'; $script:ShowNames=$false; Update-SegStyles; Render-Mods })
$segN.Add_Click({ $script:ViewMode='list'; Update-SegStyles; Render-Mods })
$chEstado.Add_Click({ $script:ShowEstado=-not $script:ShowEstado; Update-SegStyles; Render-Mods })
$chId.Add_Click({ $script:ShowId=-not $script:ShowId; Update-SegStyles; Render-Mods })
$btnRefresh.Add_Click({ $lblStatus.Text='Actualizando...'; $form.Refresh(); $script:Library=Read-Library; try{ Ensure-Thumbs }catch{}; Build-ModImages; Render-Mods; $lblStatus.Text="$($script:Library.Count) mods instalados" })
$lvProf.Add_SelectedIndexChanged({ if($script:Suppress){ return }; if($lvProf.SelectedItems.Count){ Select-Profile ([string]$lvProf.SelectedItems[0].Tag) } })
$lv.Add_SelectedIndexChanged({ if($lv.SelectedItems.Count){ $id=[string]$lv.SelectedItems[0].Tag; $m=$script:Library | Where-Object { $_.Id -eq $id } | Select-Object -First 1; if($m){ $detName.Text=$m.Name; $detDesc.Text=$(if($m.Description){$m.Description}else{'(este mod no trae descripcion en su metadata)'}); $script:SelId=$id; $btnModSteam.Visible=$true } } })
$btnModSteam.Add_Click({ if($script:SelId){ try{ Start-Process "steam://url/CommunityFilePage/$($script:SelId)" }catch{ Start-Process "https://steamcommunity.com/sharedfiles/filedetails/?id=$($script:SelId)" } } })
$btnWork.Add_Click({ try{ Start-Process "steam://url/SteamWorkshopPage/$APPID" }catch{ Start-Process "https://steamcommunity.com/app/$APPID/workshop/" } })
$btnHelp.Add_Click({ $msg="COMO FUNCIONA`n`n1. Suscribite a los mods que quieras en el Steam Workshop (boton '+ Steam Workshop'). Steam los descarga solo.`n2. En el launcher toca 'Actualizar' y apareceran aca con su portada.`n3. Crea un perfil (+ Nuevo); podes ponerle foto y descripcion.`n4. Marca los mods de ese perfil (se guardan solos).`n5. Toca JUGAR: activa SOLO esos mods y abre Isaac.`n`nClic en un mod = ves que hace (panel de abajo). 'Ver en Steam' abre su pagina.`nCerra Isaac antes de cambiar de perfil."; [Windows.Forms.MessageBox]::Show($msg,'Como funciona','OK','Information')|Out-Null })

# dialogo perfil (nuevo/editar) con foto + descripcion
function Show-ProfileDialog([string]$editName){
    $dlg=New-Object Windows.Forms.Form; $dlg.Text=$(if($editName){'Editar perfil'}else{'Nuevo perfil'}); $dlg.Size=New-Object Drawing.Size(430,340); $dlg.StartPosition='CenterParent'
    $dlg.FormBorderStyle='FixedDialog'; $dlg.MaximizeBox=$false; $dlg.MinimizeBox=$false; $dlg.BackColor=$C.Panel; $dlg.ForeColor=$C.Text; $dlg.Font=$F.Body
    $script:DlgPhoto=$null  # $null=sin cambio ; ''=quitar ; ruta=nueva
    $pv=New-Object Windows.Forms.PictureBox; $pv.SizeMode='Zoom'; $pv.Size=New-Object Drawing.Size(72,72); $pv.Location=New-Object Drawing.Point(20,20); $pv.BackColor=$C.Card; $dlg.Controls.Add($pv)
    $lbN=New-Object Windows.Forms.Label; $lbN.Text='Nombre'; $lbN.ForeColor=$C.Muted; $lbN.Font=$F.Small; $lbN.AutoSize=$true; $lbN.Location=New-Object Drawing.Point(108,18); $dlg.Controls.Add($lbN)
    $tbN=New-Object Windows.Forms.TextBox; $tbN.BorderStyle='FixedSingle'; $tbN.BackColor=$C.Card; $tbN.ForeColor=$C.Text; $tbN.Location=New-Object Drawing.Point(110,38); $tbN.Width=280; $dlg.Controls.Add($tbN)
    $btP=New-Object Windows.Forms.Button; $btP.Text='Foto...'; $btP.FlatStyle='Flat'; $btP.FlatAppearance.BorderColor=$C.Line; $btP.BackColor=$C.Card; $btP.ForeColor=$C.Text; $btP.Font=$F.Small; $btP.Location=New-Object Drawing.Point(110,66); $btP.Size=New-Object Drawing.Size(70,26); $dlg.Controls.Add($btP)
    $btPc=New-Object Windows.Forms.Button; $btPc.Text='Quitar'; $btPc.FlatStyle='Flat'; $btPc.FlatAppearance.BorderColor=$C.Line; $btPc.BackColor=$C.Card; $btPc.ForeColor=$C.Text; $btPc.Font=$F.Small; $btPc.Location=New-Object Drawing.Point(186,66); $btPc.Size=New-Object Drawing.Size(70,26); $dlg.Controls.Add($btPc)
    $lbD=New-Object Windows.Forms.Label; $lbD.Text='Descripcion'; $lbD.ForeColor=$C.Muted; $lbD.Font=$F.Small; $lbD.AutoSize=$true; $lbD.Location=New-Object Drawing.Point(20,108); $dlg.Controls.Add($lbD)
    $tbD=New-Object Windows.Forms.TextBox; $tbD.Multiline=$true; $tbD.BorderStyle='FixedSingle'; $tbD.BackColor=$C.Card; $tbD.ForeColor=$C.Text; $tbD.Location=New-Object Drawing.Point(20,128); $tbD.Size=New-Object Drawing.Size(370,90); $tbD.MaxLength=240; $dlg.Controls.Add($tbD)
    $ok=New-Object Windows.Forms.Button; $ok.Text='Guardar'; $ok.DialogResult='OK'; $ok.FlatStyle='Flat'; $ok.FlatAppearance.BorderSize=0; $ok.BackColor=$C.Accent; $ok.ForeColor='White'; $ok.Location=New-Object Drawing.Point(230,240); $ok.Size=New-Object Drawing.Size(80,32); $dlg.Controls.Add($ok)
    $ca=New-Object Windows.Forms.Button; $ca.Text='Cancelar'; $ca.DialogResult='Cancel'; $ca.FlatStyle='Flat'; $ca.FlatAppearance.BorderColor=$C.Line; $ca.BackColor=$C.Card; $ca.ForeColor=$C.Text; $ca.Location=New-Object Drawing.Point(316,240); $ca.Size=New-Object Drawing.Size(74,32); $dlg.Controls.Add($ca)
    $dlg.AcceptButton=$ok; $dlg.CancelButton=$ca
    $setPrev={ param($nm) $pp=Get-PpicPath $nm; if($script:DlgPhoto -and $script:DlgPhoto -ne '' -and (Test-Path $script:DlgPhoto)){ $pv.Image=[Drawing.Image]::FromFile($script:DlgPhoto) } elseif($pp -and $script:DlgPhoto -ne ''){ $pv.Image=[Drawing.Image]::FromFile($pp) } else { $pv.Image=(New-TileBmp $nm $nm 72 $true) } }
    if($editName){ $tbN.Text=$editName; $p=Load-Profile $editName; if($p -and $p.desc){ $tbD.Text=[string]$p.desc } }
    else { $tbN.Text=(Next-ProfileName) }
    & $setPrev $tbN.Text
    $btP.Add_Click({ $ofd=New-Object Windows.Forms.OpenFileDialog; $ofd.Filter='Imagenes|*.png;*.jpg;*.jpeg;*.gif;*.bmp'; if($ofd.ShowDialog() -eq 'OK'){ $script:DlgPhoto=$ofd.FileName; & $setPrev $tbN.Text } })
    $btPc.Add_Click({ $script:DlgPhoto=''; $pv.Image=(New-TileBmp $tbN.Text $tbN.Text 72 $true) })
    if($dlg.ShowDialog($form) -ne 'OK'){ return }
    $name=Sanitize $tbN.Text; if(-not $name){ [Windows.Forms.MessageBox]::Show('Pone un nombre','Aviso')|Out-Null; return }
    $desc=$tbD.Text.Trim()
    if($editName -and ($editName -ne $name)){ if(Test-ProfileExists $name){ [Windows.Forms.MessageBox]::Show('Ya existe ese nombre','Aviso')|Out-Null; return }
        Rename-Item (Get-ProfilePath $editName) "$name.json"; $op=Get-PpicPath $editName; if($op){ Rename-Item $op (Join-Path $script:PpicDir ("$name"+[IO.Path]::GetExtension($op))) } }
    elseif((-not $editName) -and (Test-ProfileExists $name)){ [Windows.Forms.MessageBox]::Show('Ya existe ese nombre','Aviso')|Out-Null; return }
    $ids=@(); if($editName){ $p=Load-Profile $name; if($p){ $ids=@($p.ids|%{[string]$_}) } }
    Save-Profile $name $ids $desc
    if($script:DlgPhoto -eq ''){ Remove-PpicAll $name } elseif($script:DlgPhoto){ Remove-PpicAll $name; Copy-Item $script:DlgPhoto (Join-Path $script:PpicDir ("$name"+[IO.Path]::GetExtension($script:DlgPhoto))) -Force }
    Refresh-Profiles; Select-Profile $name
}
$btnNew.Add_Click({ Show-ProfileDialog $null })
$btnEdit.Add_Click({ if($script:Active){ Show-ProfileDialog $script:Active } })
$btnDel.Add_Click({ if(-not $script:Active){ return }; $n=$script:Active
    if([Windows.Forms.MessageBox]::Show("Borrar perfil '$n'?",'Confirmar','YesNo','Warning') -eq 'Yes'){ if(Test-ProfileExists $n){ Remove-Item (Get-ProfilePath $n) -Force }; Remove-PpicAll $n; $script:Active=$null; $script:Checked.Clear(); Refresh-Profiles; Render-Mods; Update-Play } })

$btnPlay.Add_Click({
    if(-not $script:GameExe){ [Windows.Forms.MessageBox]::Show('Juego no encontrado','Error')|Out-Null; return }
    if(Test-GameRunning){ [Windows.Forms.MessageBox]::Show('Isaac esta abierto. Cerralo antes de cambiar de perfil.','Atencion')|Out-Null; return }
    if($script:Checked.Count -eq 0){ if([Windows.Forms.MessageBox]::Show('Perfil sin mods. Jugar igual?','Confirmar','YesNo','Question') -ne 'Yes'){ return } }
    try{ $btnPlay.Text='Aplicando...'; $btnPlay.Enabled=$false; $form.Refresh(); $en=Apply-ModSet @($script:Checked) $script:Library; $lblStatus.Text="Aplicados $en mods. Lanzando Isaac..."; Launch-Game; Start-Sleep -Milliseconds 500 }
    catch{ Write-Log "play err: $($_.Exception.Message)"; [Windows.Forms.MessageBox]::Show($_.Exception.Message,'Error')|Out-Null }
    finally{ $btnPlay.Text='JUGAR'; $btnPlay.Enabled=$true } })

# ---------------- INIT ----------------
$lblStatus.Text='Cargando portadas...'
try{ Ensure-Thumbs }catch{ Write-Log "thumbs init: $($_.Exception.Message)" }
Build-ModImages
$gmOk=if($script:GameExe){'juego OK'}else{'juego NO encontrado'}; $lblStatus.Text="  $($script:Library.Count) mods instalados  -  $gmOk"
Update-SegStyles
Refresh-Profiles
$names=@(Get-ProfileNames)
if($names.Count){ Select-Profile $names[-1] } else { Render-Mods }
Write-Log "app iniciada ($($script:Library.Count) mods)"
try { [void]$form.ShowDialog() } catch { Write-Log "SHOWDIALOG ERR: $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)" }
Write-Log "showdialog termino"
