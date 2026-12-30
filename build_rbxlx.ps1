$root = 'C:\Users\Darkmatter\.gemini\antigravity\scratch\RiftGrove'
$out = Join-Path $root 'RiftGrove.rbxlx'
$script:ref = 0
function Next-Ref { $script:ref++; "RBX$($script:ref)" }
function Read-Code($rel) { [System.IO.File]::ReadAllText((Join-Path $root $rel)) }
function Esc($s) { [System.Security.SecurityElement]::Escape($s) }
function CData($s) { '<![CDATA[' + $s.Replace(']]>', ']]]]><![CDATA[>') + ']]>' }

$MAT = @{
    Plastic = 256; SmoothPlastic = 272; Neon = 288; Wood = 512; WoodPlanks = 528;
    Marble = 784; Slate = 800; Concrete = 816; Granite = 832; Cobblestone = 864;
    Grass = 1280; Ground = 1360; Glass = 1568; ForceField = 1584
}

function Part-Item($name, $x, $y, $z, $sx, $sy, $sz, $r, $g, $b, $mat=256, $shape=1, $extra='') {
    [uint64]$c = [uint64]4278190080 + ([uint64]$r * 65536) + ([uint64]$g * 256) + [uint64]$b
    @"
<Item class="Part" referent="$(Next-Ref)">
  <Properties>
    <string name="Name">$(Esc $name)</string>
    <bool name="Anchored">true</bool>
    <bool name="CanCollide">true</bool>
    <token name="shape">$shape</token>
    <Color3uint8 name="Color3uint8">$c</Color3uint8>
    <token name="Material">$mat</token>
    <CoordinateFrame name="CFrame">
      <X>$x</X><Y>$y</Y><Z>$z</Z>
      <R00>1</R00><R01>0</R01><R02>0</R02>
      <R10>0</R10><R11>1</R11><R12>0</R12>
      <R20>0</R20><R21>0</R21><R22>1</R22>
    </CoordinateFrame>
    <Vector3 name="size"><X>$sx</X><Y>$sy</Y><Z>$sz</Z></Vector3>
  </Properties>
  $extra
</Item>
"@
}
function Light-Item($r, $g, $b, $range=20, $brightness=2) {
    $rf = [math]::Round($r / 255.0, 3)
    $gf = [math]::Round($g / 255.0, 3)
    $bf = [math]::Round($b / 255.0, 3)
    @"
<Item class="PointLight" referent="$(Next-Ref)">
  <Properties>
    <Color3 name="Color"><R>$rf</R><G>$gf</G><B>$bf</B></Color3>
    <float name="Range">$range</float>
    <float name="Brightness">$brightness</float>
  </Properties>
</Item>
"@
}
function Sign-Gui-BothSides($text, $r=255, $g=255, $b=255) {
    $rf = [math]::Round($r / 255.0, 3)
    $gf = [math]::Round($g / 255.0, 3)
    $bf = [math]::Round($b / 255.0, 3)
    (@(2, 5) | ForEach-Object {
        @"
<Item class="SurfaceGui" referent="$(Next-Ref)">
  <Properties>
    <string name="Name">SignFace$_</string>
    <token name="Face">$_</token>
    <bool name="LightInfluence">0</bool>
  </Properties>
  <Item class="TextLabel" referent="$(Next-Ref)">
    <Properties>
      <string name="Name">Label</string>
      <string name="Text">$(Esc $text)</string>
      <UDim2 name="Size"><XS>1</XS><XO>0</XO><YS>1</YS><YO>0</YO></UDim2>
      <float name="BackgroundTransparency">1</float>
      <bool name="TextScaled">true</bool>
      <Color3 name="TextColor3"><R>$rf</R><G>$gf</G><B>$bf</B></Color3>
    </Properties>
  </Item>
</Item>
"@
    }) -join "`n"
}
function Booth-Interact($action, $obj) {
    @"
<Item class="Attachment" referent="$(Next-Ref)">
  <Properties>
    <string name="Name">BoothPromptAttach</string>
    <CoordinateFrame name="CFrame">
      <X>0</X><Y>2.2</Y><Z>2.6</Z>
      <R00>1</R00><R01>0</R01><R02>0</R02>
      <R10>0</R10><R11>1</R11><R12>0</R12>
      <R20>0</R20><R21>0</R21><R22>1</R22>
    </CoordinateFrame>
  </Properties>
  <Item class="ProximityPrompt" referent="$(Next-Ref)">
    <Properties>
      <string name="Name">BoothPrompt</string>
      <string name="ActionText">$(Esc $action)</string>
      <string name="ObjectText">$(Esc $obj)</string>
      <bool name="Enabled">true</bool>
      <bool name="RequiresLineOfSight">false</bool>
      <float name="HoldDuration">0</float>
      <float name="MaxActivationDistance">18</float>
      <token name="KeyboardKeyCode">101</token>
    </Properties>
  </Item>
</Item>
<Item class="ClickDetector" referent="$(Next-Ref)">
  <Properties>
    <string name="Name">BoothClick</string>
    <float name="MaxActivationDistance">24</float>
  </Properties>
</Item>
"@
}
function Script-Item($cls, $name, $rel) {
    $guid = "{" + ([guid]::NewGuid().ToString().ToUpper()) + "}"
    $extraProps = ""
    if ($cls -eq 'Script') {
        $extraProps = "`n    <bool name=`"Disabled`">false</bool>`n    <token name=`"RunContext`">0</token>"
    } elseif ($cls -eq 'LocalScript') {
        $extraProps = "`n    <bool name=`"Disabled`">false</bool>"
    }
    @"
<Item class="$cls" referent="$(Next-Ref)">
  <Properties>
    <string name="Name">$(Esc $name)</string>$extraProps
    <string name="ScriptGuid">$guid</string>
    <ProtectedString name="Source">$(CData (Read-Code $rel))</ProtectedString>
  </Properties>
</Item>
"@
}
function Folder-Item($name, $children) {
    "<Item class=`"Folder`" referent=`"$(Next-Ref)`"><Properties><string name=`"Name`">$(Esc $name)</string></Properties>`n$children`n</Item>"
}
function Model-Item($name, $children) {
    "<Item class=`"Model`" referent=`"$(Next-Ref)`"><Properties><string name=`"Name`">$(Esc $name)</string></Properties>`n$children`n</Item>"
}

function Build-Tree($name, $x, $z, $scale=1, $lr=75, $lg=175, $lb=85) {
    $th = 7 * $scale
    $cw = 6.5 * $scale
    Model-Item $name (@(
        (Part-Item 'Trunk' $x ($th/2) $z (1.4*$scale) $th (1.4*$scale) 105 70 42 $MAT.Wood 1),
        (Part-Item 'Canopy' $x ($th + 1.5*$scale) $z $cw $cw $cw $lr $lg $lb $MAT.Grass 0),
        (Part-Item 'CanopyTop' ($x + 1.2*$scale) ($th + 3.2*$scale) ($z + 0.8*$scale) ($cw*0.68) ($cw*0.68) ($cw*0.68) ([math]::Min(255, $lr+25)) ([math]::Min(255, $lg+25)) ([math]::Min(255, $lb+15)) $MAT.Grass 0)
    ) -join "`n")
}

function Build-Bush($name, $x, $z, $fr=255, $fg=110, $fb=180) {
    Model-Item $name (@(
        (Part-Item 'Foliage' $x 1.0 $z 3.2 2.2 3.2 55 150 68 $MAT.Grass 0),
        (Part-Item 'Flower1' ($x-0.7) 2.1 ($z+0.4) 0.7 0.7 0.7 $fr $fg $fb $MAT.Neon 0),
        (Part-Item 'Flower2' ($x+0.6) 2.0 ($z-0.5) 0.6 0.6 0.6 255 225 90 $MAT.Neon 0)
    ) -join "`n")
}

function Build-Plot($name, $cx, $cz) {
    $slots = @()
    $idx = 1
    for ($row = 0; $row -lt 2; $row++) {
        for ($col = 0; $col -lt 3; $col++) {
            $x = $cx + ($col - 1) * 10
            $z = $cz + ($row - 0.5) * 10
            $slots += Part-Item "Slot$idx" $x 0.5 $z 7 1 7 92 62 38 $MAT.Ground
            $idx++
        }
    }
    $parts = @(
        (Part-Item 'Base' $cx 0 $cz 36 0.6 28 72 148 82 $MAT.Grass),
        (Part-Item 'BorderN' $cx 0.6 ($cz - 14.5) 37 1.4 1 122 86 52 $MAT.WoodPlanks),
        (Part-Item 'BorderS' $cx 0.6 ($cz + 14.5) 37 1.4 1 122 86 52 $MAT.WoodPlanks),
        (Part-Item 'BorderW' ($cx - 18.5) 0.6 $cz 1 1.4 30 122 86 52 $MAT.WoodPlanks),
        (Part-Item 'BorderE' ($cx + 18.5) 0.6 $cz 1 1.4 30 122 86 52 $MAT.WoodPlanks),
        (Part-Item 'OwnerSign' $cx 4.5 ($cz - 13.5) 12 3.5 0.8 34 38 56 $MAT.Slate 1 (Sign-Gui-BothSides 'Unclaimed Plot')),
        (Folder-Item 'SoilSlots' ($slots -join "`n"))
    )
    Model-Item $name ($parts -join "`n")
}

# 12 Player Plots (2 rows of 6 along North & South boulevards for 10-12 players per server)
$plotXs = @(-115, -69, -23, 23, 69, 115)
$plotModels = @()
$pIdx = 1
foreach ($px in $plotXs) {
    $plotModels += Build-Plot "Plot$pIdx" $px -58
    $pIdx++
}
foreach ($px in $plotXs) {
    $plotModels += Build-Plot "Plot$pIdx" $px 58
    $pIdx++
}
$plots = $plotModels -join "`n"

$seedShop = Model-Item 'SeedShop' (@(
    (Part-Item 'Counter' -16 2 0 10 3.5 5 120 82 50 $MAT.WoodPlanks 1 (Booth-Interact 'Open Shop' 'Seed Shop')),
    (Part-Item 'PillarL' -20.5 5 -2 0.9 9 0.9 92 60 36 $MAT.Wood),
    (Part-Item 'PillarR' -11.5 5 -2 0.9 9 0.9 92 60 36 $MAT.Wood),
    (Part-Item 'Awning' -16 9.5 0 12 1 7 55 155 255 $MAT.Neon 1 (Light-Item 80 180 255 22 1.8)),
    (Part-Item 'SignBoard' -16 11.4 -0.5 11 2.2 0.6 24 30 48 $MAT.Slate 1 (Sign-Gui-BothSides 'SEED SHOP' 120 220 255))
) -join "`n")

$sellStand = Model-Item 'SellStand' (@(
    (Part-Item 'Counter' 16 2 0 10 3.5 5 120 82 50 $MAT.WoodPlanks 1 (Booth-Interact 'Open Sell Menu' 'Crystal Merchant')),
    (Part-Item 'GoldCrate' 16 4.4 0 3.2 1.8 3.2 255 205 60 $MAT.Neon 1 (Light-Item 255 215 80 18 1.5)),
    (Part-Item 'PillarL' 11.5 5 -2 0.9 9 0.9 92 60 36 $MAT.Wood),
    (Part-Item 'PillarR' 20.5 5 -2 0.9 9 0.9 92 60 36 $MAT.Wood),
    (Part-Item 'Awning' 16 9.5 0 12 1 7 60 220 120 $MAT.Neon 1 (Light-Item 80 255 140 22 1.8)),
    (Part-Item 'SignBoard' 16 11.4 -0.5 11 2.2 0.6 24 30 48 $MAT.Slate 1 (Sign-Gui-BothSides 'SELL CRYSTALS' 120 255 155))
) -join "`n")

$decor = @(
    (Part-Item 'CrystalSpire1' -142 10 -86 5.5 20 5.5 135 70 255 $MAT.Neon 1 (Light-Item 155 80 255 38 2.5)),
    (Part-Item 'CrystalSpire2'  142 11 -86 5.5 22 5.5 65 215 255 $MAT.Neon 1 (Light-Item 70 220 255 38 2.5)),
    (Part-Item 'CrystalSpire3' -142 9   86 5.5 18 5.5 85 245 145 $MAT.Neon 1 (Light-Item 90 255 155 38 2.5)),
    (Part-Item 'CrystalSpire4'  142 12  86 5.5 24 5.5 255 190 70 $MAT.Neon 1 (Light-Item 255 200 80 38 2.5)),
    (Part-Item 'CrystalSpire5' -142 8    0 4.5 16 4.5 255 85 165 $MAT.Neon 1 (Light-Item 255 95 175 34 2.2)),
    (Part-Item 'CrystalSpire6'  142 8    0 4.5 16 4.5 95 235 255 $MAT.Neon 1 (Light-Item 105 235 255 34 2.2)),
    (Part-Item 'PlazaFloor' 0 -0.2 0 54 0.6 38 188 192 204 $MAT.Cobblestone),
    (Part-Item 'PathNorth' 0 -0.25 -29 10 0.5 24 212 215 225 $MAT.Marble),
    (Part-Item 'PathSouth' 0 -0.25  29 10 0.5 24 212 215 225 $MAT.Marble),
    (Part-Item 'BoulevardN' 0 -0.25 -38 242 0.5 8 212 215 225 $MAT.Marble),
    (Part-Item 'BoulevardS' 0 -0.25  38 242 0.5 8 212 215 225 $MAT.Marble),
    (Build-Tree 'Tree1' -38 -24 1.15 72 178 92),
    (Build-Tree 'Tree2'  38 -24 1.10 90 190 105),
    (Build-Tree 'Tree3' -38  24 1.20 130 105 235),
    (Build-Tree 'Tree4'  38  24 1.05 72 178 92),
    (Build-Tree 'Tree5' -92   0 1.30 85 205 145),
    (Build-Tree 'Tree6'  92   0 1.25 145 110 245),
    (Build-Tree 'Tree7' -136 -28 1.20 90 195 115),
    (Build-Tree 'Tree8'  136 -28 1.15 155 100 245),
    (Build-Tree 'Tree9' -136  28 1.15 75 185 100),
    (Build-Tree 'Tree10' 136  28 1.25 95 210 155),
    (Build-Bush 'Bush1' -10 -15 255 105 180),
    (Build-Bush 'Bush2'  10 -15 110 215 255),
    (Build-Bush 'Bush3' -10  15 255 215 80),
    (Build-Bush 'Bush4'  10  15 185 110 255)
) -join "`n"

$spawn = @"
<Item class="SpawnLocation" referent="$(Next-Ref)">
  <Properties>
    <string name="Name">SpawnLocation</string>
    <bool name="Anchored">true</bool>
    <bool name="CanCollide">true</bool>
    <token name="Material">$($MAT.Marble)</token>
    <CoordinateFrame name="CFrame">
      <X>0</X><Y>0.3</Y><Z>12</Z>
      <R00>1</R00><R01>0</R01><R02>0</R02>
      <R10>0</R10><R11>1</R11><R12>0</R12>
      <R20>0</R20><R21>0</R21><R22>1</R22>
    </CoordinateFrame>
    <Vector3 name="size"><X>10</X><Y>0.5</Y><Z>10</Z></Vector3>
  </Properties>
</Item>
"@

$workspace = "<Item class=`"Workspace`" referent=`"$(Next-Ref)`"><Properties><string name=`"Name`">Workspace</string></Properties>`n" +
    (Part-Item 'IslandBase' 0 -3 0 310 5 200 78 86 102 $MAT.Slate) + "`n" +
    $spawn + "`n" +
    (Folder-Item 'Map' (@(
        $seedShop,
        $sellStand,
        (Folder-Item 'Plots' $plots),
        (Folder-Item 'Decor' $decor)
    ) -join "`n")) + "`n" +
    (Folder-Item 'ActivePlants' '') + "`n</Item>"

$lighting = @"
<Item class="Lighting" referent="$(Next-Ref)">
  <Properties>
    <string name="Name">Lighting</string>
    <float name="Brightness">2.4</float>
    <float name="ClockTime">14.2</float>
  </Properties>
  <Item class="Atmosphere" referent="$(Next-Ref)">
    <Properties><float name="Density">0.26</float></Properties>
  </Item>
  <Item class="BloomEffect" referent="$(Next-Ref)">
    <Properties>
      <float name="Intensity">0.65</float>
      <float name="Size">28</float>
      <float name="Threshold">0.88</float>
    </Properties>
  </Item>
  <Item class="ColorCorrectionEffect" referent="$(Next-Ref)">
    <Properties>
      <float name="Saturation">0.18</float>
      <float name="Contrast">0.08</float>
    </Properties>
  </Item>
  <Item class="SunRaysEffect" referent="$(Next-Ref)">
    <Properties>
      <float name="Intensity">0.18</float>
      <float name="Spread">0.65</float>
    </Properties>
  </Item>
</Item>
"@

$pps = @"
<Item class="ProximityPromptService" referent="$(Next-Ref)">
  <Properties>
    <string name="Name">ProximityPromptService</string>
    <bool name="Enabled">true</bool>
  </Properties>
</Item>
"@

$repStorage = "<Item class=`"ReplicatedStorage`" referent=`"$(Next-Ref)`"><Properties><string name=`"Name`">ReplicatedStorage</string></Properties>`n" +
    (Folder-Item 'Modules' (@(
        (Script-Item 'ModuleScript' 'SeedData' 'src\ReplicatedStorage\Modules\SeedData.luau'),
        (Script-Item 'ModuleScript' 'MutationData' 'src\ReplicatedStorage\Modules\MutationData.luau'),
        (Script-Item 'ModuleScript' 'FormatNumber' 'src\ReplicatedStorage\Modules\FormatNumber.luau'),
        (Script-Item 'ModuleScript' 'MonetizationConfig' 'src\ReplicatedStorage\Modules\MonetizationConfig.luau')
    ) -join "`n")) + "`n" +
    (Folder-Item 'Remotes' '') + "`n" +
    (Folder-Item 'Assets' (Folder-Item 'PlantModels' '')) + "`n</Item>"

$sss = "<Item class=`"ServerScriptService`" referent=`"$(Next-Ref)`"><Properties><string name=`"Name`">ServerScriptService</string></Properties>`n" +
    (Folder-Item 'Core' (@(
        (Script-Item 'Script' 'DataManager' 'src\ServerScriptService\Core\DataManager.server.luau'),
        (Script-Item 'Script' 'PlotManager' 'src\ServerScriptService\Core\PlotManager.server.luau'),
        (Script-Item 'Script' 'FarmServer' 'src\ServerScriptService\Core\FarmServer.server.luau'),
        (Script-Item 'Script' 'WeatherManager' 'src\ServerScriptService\Core\WeatherManager.server.luau'),
        (Script-Item 'Script' 'TradeManager' 'src\ServerScriptService\Core\TradeManager.server.luau')
    ) -join "`n")) + "`n" +
    (Folder-Item 'Monetization' (Script-Item 'Script' 'StoreHandler' 'src\ServerScriptService\Monetization\StoreHandler.server.luau')) + "`n</Item>"

$starterPlayer = "<Item class=`"StarterPlayer`" referent=`"$(Next-Ref)`"><Properties><string name=`"Name`">StarterPlayer</string></Properties>`n" +
    "<Item class=`"StarterPlayerScripts`" referent=`"$(Next-Ref)`"><Properties><string name=`"Name`">StarterPlayerScripts</string></Properties>`n" +
    (Script-Item 'LocalScript' 'FarmClient' 'src\StarterPlayer\StarterPlayerScripts\FarmClient.client.luau') + "`n" +
    (Script-Item 'LocalScript' 'WeatherEffects' 'src\StarterPlayer\StarterPlayerScripts\WeatherEffects.client.luau') + "`n" +
    (Script-Item 'LocalScript' 'UIController' 'src\StarterPlayer\StarterPlayerScripts\UIController.client.luau') + "`n" +
    (Script-Item 'LocalScript' 'EffectsClient' 'src\StarterPlayer\StarterPlayerScripts\EffectsClient.client.luau') + "`n</Item>`n</Item>"

$xml = @"
<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
$workspace
$lighting
$pps
$repStorage
$sss
$starterPlayer
</roblox>
"@

[System.IO.File]::WriteAllText($out, $xml, [System.Text.Encoding]::UTF8)
[xml]$doc = Get-Content -Raw $out
Write-Output "ALL VALID! Size: $((Get-Item $out).Length) bytes | Modules: $($doc.SelectNodes('//Item[@class="ModuleScript"]').Count)"
