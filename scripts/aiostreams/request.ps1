# Windows PowerShell 5.1. In-player login data is scoped to the save process.
[CmdletBinding(DefaultParameterSetName='Search')]
param(
    [Parameter(ParameterSetName='Save', Mandatory)][switch]$SaveLogin,
    [Parameter(ParameterSetName='Search', Mandatory)]
    [ValidateSet('movie','series','anime')][string]$Type,
    [Parameter(ParameterSetName='Search', Mandatory)]
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9:_-]{0,159}$')][string]$Id
)
$ErrorActionPreference = 'Stop'
# mpv can inherit a PowerShell 7 module path. Use Windows PowerShell's bundled cmdlets.
$env:PSModulePath = "$PSHOME\Modules"

$folder = Join-Path $env:LOCALAPPDATA 'mpv-aiostreams'
$account = Join-Path $folder 'profile-v1.dpapi'

function Test-Profile($server, $pair) {
    if ($server -cnotmatch '^https?://[a-zA-Z0-9.-]+(:[0-9]+)?(/[a-zA-Z0-9_.-]+)*/api/v1/search$') { return $false }
    $address = [uri]$server
    if (-not $address.Host -or $address.Port -eq 0) { return $false }
    if ($address.Scheme -ne 'https' -and $address.Host -ne '127.0.0.1') { return $false }
    return ($pair -match '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}:[^\r\n]+$')
}

if ($SaveLogin) {
    try {
        $pair = $env:MPV_AIO_LOGIN
        $env:MPV_AIO_LOGIN = $null
        $server = $env:MPV_AIO_SERVER
        if (-not (Test-Profile $server $pair)) { exit 2 }
        $secure = ConvertTo-SecureString ($server + [char]10 + $pair) -AsPlainText -Force
        [void][IO.Directory]::CreateDirectory($folder)
        [IO.File]::WriteAllText($account, ($secure | ConvertFrom-SecureString))
        exit 0
    } catch { exit 1 }
}

try {
    $secure = ConvertTo-SecureString ([IO.File]::ReadAllText($account).Trim())
    $endpoint, $login = [Net.NetworkCredential]::new('', $secure).Password.Split([char]10)
    if (-not (Test-Profile $endpoint $login)) { exit 10 }
} catch { exit 10 }
try {
    Add-Type -AssemblyName System.Net.Http
    $handler = [Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect = $false
    $handler.AutomaticDecompression = 'GZip, Deflate'
    $client = [Net.Http.HttpClient]::new($handler)
    $client.Timeout = [TimeSpan]::FromSeconds(90)
    $client.MaxResponseContentBufferSize = 16MB
    $token = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($login))
    $client.DefaultRequestHeaders.Authorization = [Net.Http.Headers.AuthenticationHeaderValue]::new('Basic', $token)
    $url = $endpoint + '?type=' + $Type + '&id=' + [uri]::EscapeDataString($Id) + '&format=true'
    $reply = $client.GetAsync($url).GetAwaiter().GetResult()
    # Pass the HTTP status and UTF-8 body to Lua. Never print a request header or exception.
    $bytes = $reply.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
    [Console]::WriteLine([int]$reply.StatusCode)
    [Console]::OpenStandardOutput().Write($bytes, 0, $bytes.Length)
} catch {
    exit 11
} finally {
    if ($reply) { $reply.Dispose() }
    if ($client) { $client.Dispose() }
}
