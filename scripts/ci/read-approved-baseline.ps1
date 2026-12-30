function Read-ApprovedBaseline {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Digest)
    if ($Digest -cnotmatch '^[a-f0-9]{64}$') { throw 'Invalid baseline identity.' }
    try {
        $file=Get-Item -LiteralPath $Path -ErrorAction Stop
        if ($file.PSIsContainer -or $file.Length -gt 16MB) { throw 'Invalid baseline.' }
        $bytes=[IO.File]::ReadAllBytes($file.FullName)
        if ($bytes.Length -gt 16MB) { throw 'Invalid baseline.' }
        $sha=[Security.Cryptography.SHA256]::Create()
        try { $actual=[Convert]::ToHexString($sha.ComputeHash($bytes)).ToLowerInvariant() } finally { $sha.Dispose() }
        if ($actual -cne $Digest) { throw 'Baseline digest mismatch.' }
        $json=[Text.UTF8Encoding]::new($false,$true).GetString($bytes).TrimStart([char]0xfeff)
        $baseline=ConvertFrom-Json -InputObject $json -AsHashtable -Depth 100 -ErrorAction Stop
        if ($baseline -isnot [System.Collections.IDictionary]) { throw 'Invalid baseline.' }
        $baseline
    } catch { throw 'Unable to verify the approved freshness baseline.' }
}
