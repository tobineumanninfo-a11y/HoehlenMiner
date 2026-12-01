# build.ps1 - baut aus src/ die Place-Datei HoehlenMiner.rbxlx (in Roblox Studio oeffnen -> Play).
# Aufruf:  powershell -ExecutionPolicy Bypass -File build.ps1
# Namensregeln (wie bei Rojo): *.server.luau = Script, *.client.luau = LocalScript,
# *.luau = ModuleScript, Ordner = Folder (bzw. Service, wenn der Ordner so heisst).

$ErrorActionPreference = 'Stop'
$src = Join-Path $PSScriptRoot 'src'
$out = Join-Path $PSScriptRoot 'HoehlenMiner.rbxlx'
$script:refCounter = 0
$serviceClasses = @('ReplicatedStorage', 'ServerScriptService', 'ServerStorage', 'StarterGui', 'StarterPack',
    'StarterPlayer', 'StarterPlayerScripts', 'StarterCharacterScripts')

function Get-NextRef {
    $script:refCounter++
    return "RBX$($script:refCounter)"
}

function ConvertTo-XmlText([string]$text) {
    return [System.Security.SecurityElement]::Escape($text)
}

function Get-ScriptXml([System.IO.FileInfo]$file) {
    $name = $file.Name
    if ($name.EndsWith('.server.luau')) { $class = 'Script'; $base = $name.Substring(0, $name.Length - 12) }
    elseif ($name.EndsWith('.client.luau')) { $class = 'LocalScript'; $base = $name.Substring(0, $name.Length - 12) }
    elseif ($name.EndsWith('.luau')) { $class = 'ModuleScript'; $base = $name.Substring(0, $name.Length - 5) }
    else { return '' }

    $source = [System.IO.File]::ReadAllText($file.FullName)
    if ($source.Contains(']]>')) { throw "']]>' ist in $($file.FullName) nicht erlaubt." }
    $ref = Get-NextRef
    $xmlName = ConvertTo-XmlText $base
    return "<Item class=""$class"" referent=""$ref""><Properties><string name=""Name"">$xmlName</string>" +
        "<ProtectedString name=""Source""><![CDATA[" + $source + "]]></ProtectedString></Properties></Item>`n"
}

function Get-ContainerXml([System.IO.DirectoryInfo]$dir) {
    $class = if ($serviceClasses -contains $dir.Name) { $dir.Name } else { 'Folder' }
    $ref = Get-NextRef
    $xmlName = ConvertTo-XmlText $dir.Name
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append("<Item class=""$class"" referent=""$ref""><Properties><string name=""Name"">$xmlName</string></Properties>`n")
    foreach ($sub in (Get-ChildItem -LiteralPath $dir.FullName -Directory | Sort-Object Name)) {
        [void]$sb.Append((Get-ContainerXml $sub))
    }
    foreach ($file in (Get-ChildItem -LiteralPath $dir.FullName -File | Sort-Object Name)) {
        [void]$sb.Append((Get-ScriptXml $file))
    }
    [void]$sb.Append("</Item>`n")
    return $sb.ToString()
}

$sb = New-Object System.Text.StringBuilder
[void]$sb.Append('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">' + "`n")
foreach ($top in (Get-ChildItem -LiteralPath $src -Directory | Sort-Object Name)) {
    [void]$sb.Append((Get-ContainerXml $top))
}
[void]$sb.Append('</roblox>')
[System.IO.File]::WriteAllText($out, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
Write-Host "Fertig: $out"
