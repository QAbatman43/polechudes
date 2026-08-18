param(
    [int] $Port = 8080
)

$ErrorActionPreference = "Stop"

$root = [System.IO.Path]::GetFullPath($PSScriptRoot)
$mimeTypes = @{
    ".css"  = "text/css; charset=utf-8"
    ".html" = "text/html; charset=utf-8"
    ".js"   = "application/javascript; charset=utf-8"
    ".json" = "application/json; charset=utf-8"
    ".txt"  = "text/plain; charset=utf-8"
    ".exe"  = "application/octet-stream"
    ".fnt"  = "application/octet-stream"
    ".lib"  = "application/octet-stream"
    ".ovl"  = "application/octet-stream"
}

function Send-Response {
    param(
        [Parameter(Mandatory = $true)] [System.Net.Sockets.NetworkStream] $Stream,
        [Parameter(Mandatory = $true)] [int] $Status,
        [Parameter(Mandatory = $true)] [string] $Reason,
        [Parameter(Mandatory = $true)] [byte[]] $Body,
        [Parameter(Mandatory = $true)] [string] $ContentType,
        [switch] $HeadOnly
    )

    $headers = @(
        "HTTP/1.1 $Status $Reason",
        "Content-Type: $ContentType",
        "Content-Length: $($Body.Length)",
        "Cache-Control: no-store",
        "Connection: close",
        "",
        ""
    ) -join "`r`n"

    $headerBytes = [System.Text.Encoding]::ASCII.GetBytes($headers)
    $Stream.Write($headerBytes, 0, $headerBytes.Length)

    if (-not $HeadOnly -and $Body.Length -gt 0) {
        $Stream.Write($Body, 0, $Body.Length)
    }
}

$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $Port)
$listener.Start()

$url = "http://localhost:$Port/"
Write-Host "OpenPole web server is running at $url"
Write-Host "Press Ctrl+C in this window to stop it."

try {
    Start-Process $url | Out-Null
} catch {
    Write-Host "Open this URL manually: $url"
}

try {
    while ($true) {
        $client = $listener.AcceptTcpClient()

        try {
            $stream = $client.GetStream()
            $stream.ReadTimeout = 3000
            $stream.WriteTimeout = 3000
            $reader = [System.IO.StreamReader]::new($stream, [System.Text.Encoding]::ASCII, $false, 8192, $true)
            $requestLine = $reader.ReadLine()

            while ($true) {
                $line = $reader.ReadLine()
                if ($null -eq $line -or $line -eq "") {
                    break
                }
            }

            if ([string]::IsNullOrWhiteSpace($requestLine)) {
                continue
            }

            $parts = $requestLine.Split(" ")
            if ($parts.Count -lt 2) {
                $body = [System.Text.Encoding]::UTF8.GetBytes("Bad request")
                Send-Response -Stream $stream -Status 400 -Reason "Bad Request" -Body $body -ContentType "text/plain; charset=utf-8"
                continue
            }

            $method = $parts[0]
            if ($method -ne "GET" -and $method -ne "HEAD") {
                $body = [System.Text.Encoding]::UTF8.GetBytes("Method not allowed")
                Send-Response -Stream $stream -Status 405 -Reason "Method Not Allowed" -Body $body -ContentType "text/plain; charset=utf-8"
                continue
            }

            $requestPath = ($parts[1] -split "\?")[0]
            if ($requestPath -eq "/") {
                $requestPath = "/index.html"
            }

            $requestPath = [System.Uri]::UnescapeDataString($requestPath)
            $relativePath = $requestPath.TrimStart("/").TrimStart("\").Replace("/", [System.IO.Path]::DirectorySeparatorChar)
            $filePath = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($root, $relativePath))

            if (-not $filePath.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) {
                $body = [System.Text.Encoding]::UTF8.GetBytes("Forbidden")
                Send-Response -Stream $stream -Status 403 -Reason "Forbidden" -Body $body -ContentType "text/plain; charset=utf-8" -HeadOnly:($method -eq "HEAD")
                continue
            }

            if (-not [System.IO.File]::Exists($filePath)) {
                $body = [System.Text.Encoding]::UTF8.GetBytes("Not found")
                Send-Response -Stream $stream -Status 404 -Reason "Not Found" -Body $body -ContentType "text/plain; charset=utf-8" -HeadOnly:($method -eq "HEAD")
                continue
            }

            $extension = [System.IO.Path]::GetExtension($filePath).ToLowerInvariant()
            $contentType = if ($mimeTypes.ContainsKey($extension)) { $mimeTypes[$extension] } else { "application/octet-stream" }
            $body = [System.IO.File]::ReadAllBytes($filePath)

            Send-Response -Stream $stream -Status 200 -Reason "OK" -Body $body -ContentType $contentType -HeadOnly:($method -eq "HEAD")
        } catch {
            try {
                $body = [System.Text.Encoding]::UTF8.GetBytes("Server error")
                Send-Response -Stream $stream -Status 500 -Reason "Internal Server Error" -Body $body -ContentType "text/plain; charset=utf-8"
            } catch {
            }
        } finally {
            $client.Close()
        }
    }
} finally {
    $listener.Stop()
}
