Describe 'Public IP recovery candidates' {
    It 'protects candidates and keeps their inputs private in both lifecycle domains' {
        $stacks = Join-Path $PSScriptRoot '..\..\stacks'
        $roots = @((Join-Path $stacks 'shared-networking\recovery-candidates'), (Join-Path $stacks 'resource-groups\recovery-templates'))
        foreach ($root in $roots) {
            $hcl = Get-Content -Raw -LiteralPath (Join-Path $root 'public-ips.tf.txt')
            $hcl | Should Match 'for_each\s*=\s*toset\(nonsensitive\(keys\(var\.recovery_public_ips\)\)\)'
            $hcl | Should Match '(?s)lifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
            $hcl | Should Not Match '(?i)/subscriptions/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
            $inputs = Get-Content -Raw -LiteralPath (Join-Path $root 'public-ip-inputs.tf.txt')
            $inputs | Should Match '(?s)variable\s+"recovery_public_ips"\s*\{.*sensitive\s*=\s*true'
            $inputs | Should Match '\^public_ip_\[0-9\]\+\$'
        }
        foreach ($name in @('public-ips.tf.txt', 'public-ip-inputs.tf.txt')) {
            (Get-Content -Raw -LiteralPath (Join-Path $roots[0] $name)) | Should Be (Get-Content -Raw -LiteralPath (Join-Path $roots[1] $name))
        }
    }
}
