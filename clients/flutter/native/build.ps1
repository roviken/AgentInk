param([string]$OutputDirectory)
$ErrorActionPreference = "Stop"
$sourceFiles = @('CodexCli','UsageProvider') | ForEach-Object { Join-Path $PSScriptRoot "../../windows/$_.cs" }
$sourceFiles += "$PSScriptRoot\Bridge.cs"
$exe = Join-Path $OutputDirectory "AgentInkBridge.exe"
$framework = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319'
Remove-Item Env:LIB -ErrorAction SilentlyContinue
& (Join-Path $framework 'csc.exe') /nologo /define:CODEX_ONLY /target:exe "/win32icon:$PSScriptRoot\..\windows\runner\resources\app_icon.ico" /platform:x64 /optimize+ /codepage:65001 "/out:$exe" `
    /reference:System.Windows.Forms.dll /reference:System.Drawing.dll /reference:System.Web.Extensions.dll /reference:System.Management.dll /reference:System.Security.dll $sourceFiles
if ($LASTEXITCODE -ne 0) { throw 'Desktop compilation failed.' }
