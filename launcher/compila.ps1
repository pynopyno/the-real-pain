# Compila il launcher. Uso: compila.ps1 -Repo utente/repo -Uscita cartella\TheRealPain-Launcher.exe
param([Parameter(Mandatory)][string]$Repo, [Parameter(Mandatory)][string]$Uscita, [switch]$Prova)
$ErrorActionPreference = 'Stop'
if ($Repo -notmatch '^[\w.-]+/[\w.-]+$') { throw "Repo non valida: $Repo" }
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("trp_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null
try {
    $src = [IO.File]::ReadAllText("$PSScriptRoot\Launcher.cs").Replace('@REPO@', $Repo)
    [IO.File]::WriteAllText("$tmp\Launcher.cs", $src, (New-Object Text.UTF8Encoding $true))
    # icona: il png del gioco dentro un .ico
    Add-Type -AssemblyName System.Drawing
    $img = New-Object Drawing.Bitmap ([Drawing.Image]::FromFile("$PSScriptRoot\..\assets\icon.png")), 256, 256
    $ms = New-Object IO.MemoryStream; $img.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $png = $ms.ToArray()
    $w = New-Object IO.BinaryWriter ([IO.File]::Create("$tmp\i.ico"))
    foreach ($v in 0, 1, 1) { $w.Write([uint16]$v) }
    foreach ($v in 0, 0, 0, 0) { $w.Write([byte]$v) }
    $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$png.Length); $w.Write([uint32]22); $w.Write($png); $w.Close()
    $opt = @('/nologo', '/target:winexe', '/optimize', "/out:$Uscita", "/win32icon:$tmp\i.ico", '/r:System.Windows.Forms.dll', '/r:System.Drawing.dll', '/r:System.Web.Extensions.dll', '/r:System.IO.Compression.dll', '/r:System.IO.Compression.FileSystem.dll')
    if ($Prova) { $opt += '/define:PROVA' }
    & "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" @opt "$tmp\Launcher.cs"
    if ($LASTEXITCODE) { throw 'Compilazione fallita' }
} finally { Remove-Item -Recurse -Force $tmp }
