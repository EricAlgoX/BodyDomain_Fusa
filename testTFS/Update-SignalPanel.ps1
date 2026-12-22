# Regenerate the target area only. CAPL handlers must be installed separately.
param([ValidateRange(0,48)][int]$PreviewCount=0)
$ErrorActionPreference='Stop'
$panel=Join-Path $PSScriptRoot 'Panels/FaultInjectionClassic.xvp'
[xml]$d=Get-Content $panel -Raw -Encoding UTF8
$c=Get-Content (Join-Path $PSScriptRoot 'CANoe Config/Body1080.cfg') -Raw -Encoding UTF8
[xml]$v=[regex]::Match($c,'(?s)<systemvariables version=.*?</systemvariables>').Value
$db=@{}
foreach($line in Get-Content (Join-Path $PSScriptRoot 'DBC/testTFS.dbc')){
 if($line -match '^BO_ (\d+) (\w+):'){$id=[int]$Matches[1];$msg=$Matches[2]}
 if($line -match '^\s+SG_ (\w+)\s'){$db["$msg.$($Matches[1])"]=$id}
}
$items=@($v.SelectNodes("//namespace[@name='testFI']/variable[@name='SigTarget']//valuetableentry")|Sort-Object {[int]$_.value})
if($items.Count -lt 1 -or $items.Count -gt 48){throw 'Expected 1..48 registered targets'}
$labels=@{IgnitionStatus='点火状态误报';LockRequest='门锁请求异常';WindowRequest='车窗请求异常';PinchDetected='防夹检测误报或漏报';DoorFL='左前门触点';DoorFR='右前门触点';DoorRL='左后门触点';DoorRR='右后门触点';TailgateOpen='尾门触点'}
$count=$items.Count
if($PreviewCount){$count=$PreviewCount}
function Set-Field($o,$name,$val){$o.SelectSingleNode("Property[@Name='$name']").InnerText="$val"}
function Add-Widget($owner,$widget){[void]$owner.InsertBefore($widget,$owner.SelectSingleNode('Property'))}
function New-Container($source,$name,$loc,$size){
 $o=$source.CloneNode($true)
 foreach($child in @($o.SelectNodes('Object'))){[void]$o.RemoveChild($child)}
 $o.Name=$o.ControlName=$name
 Set-Field $o Name $name
 Set-Field $o Location $loc
 Set-Field $o Size $size
 return $o
}
$root=$d.SelectSingleNode("//Object[@Name='VectorTabPage1']")
function New-ChoiceButton($num,$key,$value,$caption,$loc,$size){
 $o=$d.SelectSingleNode("//Object[@Name='ButtonControl120']").CloneNode($true)
 $o.Name=$o.ControlName="ButtonControl$num"
 Set-Field $o Name $o.Name
 Set-Field $o TabIndex $num
 Set-Field $o Text $caption
 Set-Field $o Size $size
 Set-Field $o Location $loc
 Set-Field $o SymbolConfiguration "6;16;testFI;;;$key;1;;;-1;;;;"
 $entry=$v.SelectSingleNode("//namespace[@name='testFI']/variable[@name='$key']//valuetableentry[@value='$value']")
 if(!$entry -and !$PreviewCount){throw "Missing $key $value"}
 $desc=[Security.SecurityElement]::Escape([string]$entry.description)
 [void]$o.RemoveChild($o.SelectSingleNode("Property[@Name='PressValue']"))
 foreach($action in 'PressValue','ReleaseValue'){
  foreach($suffix in 'VTXml','VT',''){
   $prop=$d.CreateElement('Property')
   $prop.SetAttribute('Name',"$action$suffix")
   $prop.InnerText=switch($suffix){
    'VTXml' {"<Version>2</Version><LowerUpper>Lower</LowerUpper><RxValue>$desc</RxValue>"}
    'VT' {"1;Lower;$($entry.description)"}
    default {"$value"}
   }
   [void]$o.AppendChild($prop)
  }
 }
 return $o
}
function Add-Selector($page,$idx,$key,$caption,$x,$y,$width){
 $o=$d.SelectSingleNode("//Object[@Name='TextBoxControl106']").CloneNode($true)
 $o.Name=$o.ControlName="TextBoxControl$idx"
 Set-Field $o Name $o.Name
 Set-Field $o TabIndex $idx
 Set-Field $o SymbolConfiguration "6;16;testFI;;;$key;1;;;-1;;;;"
 Set-Field $o Location "$x, $y"
 Set-Field $o Size "$width, 24"
 Set-Field $o DescriptionText $caption
 Set-Field $o DescriptionSize "$($width-53), 21"
 Add-Widget $page $o
}
$second=$d.SelectSingleNode("//Object[@Name='VectorTabPage2']")
$third=$d.SelectSingleNode("//Object[@Name='VectorTabPage3']")
foreach($old in @($d.SelectNodes("//Object[contains(@Type,'RadioButtonControl') or (contains(@Type,'ButtonControl') or contains(@Type,'TextBoxControl')) and Property[contains(.,';SigMode;') or contains(.,';SigTarget;') or contains(.,';BlockTarget;') or contains(.,';E2EMode;')] or @Name='VectorTabControlTarget']"))){
 [void]$old.ParentNode.RemoveChild($old)
}
function Set-Banner($idx,$caption,$width){
 $o=$d.SelectSingleNode("//Object[@Name='StaticTextControl$idx']")
 Set-Field $o Text $caption
 Set-Field $o Size "$width, 22"
}
Set-Banner 350 "  信号 $count / 48   ·   固定值覆盖" 393
Set-Banner 130 '  BLOCK   0 帧持续   /   右侧超时和恢复对应 0x000' 408
Set-Banner 150 '  0x120   IntegrityDemo     /     Counter + CRC    100 ms' 408
Add-Selector $root 801 SigTarget '信号编号' 429 83 140
Add-Selector $second 803 BlockTarget '报文编号' 428 3 150
Add-Selector $third 804 E2EMode '类型编号' 428 7 150
for($i=0;$i -lt 4;$i++){
 $txt=@('0x000 动力','0x001 门锁','0x003 车窗','0x005 门触点')[$i]
 Add-Widget $second (New-ChoiceButton (720+$i) BlockTarget $i "$i  $txt" "$(14+141*$i), 33" '135, 26')
 if($i -eq 3){continue}
 $txt=@('计数冻结','计数跳变 +2','CRC 错误 Bit 0')[$i]
 Add-Widget $third (New-ChoiceButton (730+$i) E2EMode $i "$i  $txt" "$(14+188*$i), 39" '180, 26')
}
$tabs=New-Container $root.ParentNode VectorTabControlTarget '6, 1' '576, 81'
Set-Field $tabs TabIndex 499
Add-Widget $root $tabs
for($i=0;$i -lt 48;$i++){
 if($i%4 -eq 0){
  $num=1+[int]($i/4)
  $page=New-Container $root "VectorTabPageTarget$num" '4, 25' '568, 52'
  Set-Field $page Text "$num"
  Add-Widget $tabs $page
 }
 $loc="$(2+282*($i%2)), $(25*[math]::Floor(($i%4)/2))"
 if($i -ge $count){
  $o=$d.SelectSingleNode("//Object[@Name='StaticTextControl350']").CloneNode($true)
  $o.Name=$o.ControlName="StaticTextControl$(900+$i)"
  Set-Field $o Name $o.Name
  Set-Field $o Text ('   {0:D2}     预留   ·   未配置信号' -f ($i+1))
  Set-Field $o ForeColor '110, 118, 126'
  Set-Field $o BackColor '240, 240, 240'
  Set-Field $o Size '280, 24'
  Set-Field $o Location $loc
 }else{
  if($PreviewCount){$label="Preview $i"}
  else{
   $key=$items[$i].description
   if([int]$items[$i].value -ne ($i+1) -or !$db.ContainsKey($key)){throw "Invalid SigTarget $i $key"}
   $label=("{0:D2}   0x{1:X3}   {2}" -f ($i+1),$db[$key],$labels[$key.Split(".")[1]])
   if(!$labels.ContainsKey($key.Split(".")[1])){$label=("{0:D2}   0x{1:X3}   {2}" -f ($i+1),$db[$key],$key.Split(".")[1])}
   if($label.Length -gt 36){throw "Shorten label for $key"}
  }
  $o=New-ChoiceButton (500+$i) SigTarget ($i+1) $label $loc '280, 24'
 }
 Add-Widget $page $o
}
[xml]$out=$d.OuterXml
$targets=$out.SelectNodes("//Object[contains(@Type,'ButtonControl') and Property[@Name='SymbolConfiguration' and contains(.,';SigTarget;')]]")
if($targets.Count -ne $count){throw 'Target count mismatch'}
foreach($parent in $out.SelectNodes("//Object[Object and not(contains(@Type,'VectorTabControl'))]")){
 $w,$h=[int[]]$parent.SelectSingleNode("Property[@Name='Size']").InnerText.Split(',')
 $rects=@()
 foreach($child in $parent.Object){
  $x,$y=[int[]]$child.SelectSingleNode("Property[@Name='Location']").InnerText.Split(',')
  $u,$b=[int[]]$child.SelectSingleNode("Property[@Name='Size']").InnerText.Split(',')
  if($x -lt 0 -or $y -lt 0 -or $x+$u -gt $w -or $y+$b -gt $h){throw "Bounds $($child.Name)"}
  foreach($r in $rects){if($x -lt $r[2] -and $y -lt $r[3] -and $x+$u -gt $r[0] -and $y+$b -gt $r[1]){throw "Overlap $($child.Name) $($r[4])"}}
  $rects+=,($x,$y,($x+$u),($y+$b),$child.Name)
 }
}
if(!$PreviewCount){$out.Save($panel)}
"Targets=$count Pages=$num Preview=$PreviewCount"



