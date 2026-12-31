Describe 'Private DNS recovery candidates' {
    It 'protects zones and links and binds each link to a recovered zone' {
        $root = Join-Path $PSScriptRoot '..\..\stacks\shared-networking\recovery-candidates'
        $hcl = Get-Content -Raw -LiteralPath (Join-Path $root 'private-dns.tf.txt')
        $blocks = @([regex]::Matches($hcl, '(?ms)^resource\s+"[^\"]+"\s+"[^\"]+"\s*\{.*?(?=^resource\s+|\z)'))
        $blocks.Count | Should Be 2
        foreach ($block in $blocks) {
            $block.Value | Should Match '(?s)lifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
        }
        $hcl | Should Match 'private_dns_zone_name\s*=\s*azurerm_private_dns_zone\.recovery\[nonsensitive\('
        $hcl | Should Match 'virtual_network_id\s*=\s*var\.recovery_private_dns_links'
        $hcl | Should Not Match '(?i)/subscriptions/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        $inputs = Get-Content -Raw -LiteralPath (Join-Path $root 'private-dns-inputs.tf.txt')
        $inputs | Should Match 'contains\(keys\(var\.recovery_private_dns_zones\), link\.zone_key\)'
        @([regex]::Matches($inputs, '(?m)^\s*sensitive\s*=\s*true')).Count | Should Be 2
    }
}
