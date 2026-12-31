Describe 'Network security group recovery candidates' {
    It 'protects candidates and keeps network rules private' {
        $root = Join-Path $PSScriptRoot '..\..\stacks\shared-networking\recovery-candidates'
        $hcl = Get-Content -Raw -LiteralPath (Join-Path $root 'network-security-groups.tf.txt')
        $hcl | Should Match 'for_each\s*=\s*toset\(nonsensitive\(keys\(var\.recovery_network_security_groups\)\)\)'
        $hcl | Should Match '(?s)lifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
        $hcl | Should Match '(?s)dynamic\s+"security_rule"\s*\{'
        $hcl | Should Not Match '(?i)/subscriptions/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        $inputs = Get-Content -Raw -LiteralPath (Join-Path $root 'network-security-group-inputs.tf.txt')
        $inputs | Should Match '(?s)variable\s+"recovery_network_security_groups"\s*\{.*sensitive\s*=\s*true'
        $inputs | Should Match '\^nsg_\[0-9\]\+\$'
    }
}
