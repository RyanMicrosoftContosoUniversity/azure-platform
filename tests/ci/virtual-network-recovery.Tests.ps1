Describe 'Virtual network recovery candidates' {
    It 'protects candidates and keeps subnet and network references private' {
        $root = Join-Path $PSScriptRoot '..\..\stacks\shared-networking\recovery-candidates'
        $hcl = Get-Content -Raw -LiteralPath (Join-Path $root 'virtual-networks.tf.txt')
        $hcl | Should Match 'for_each\s*=\s*toset\(nonsensitive\(keys\(var\.recovery_virtual_networks\)\)\)'
        $hcl | Should Match '(?s)lifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
        $hcl | Should Match '(?m)^\s*subnet\s*=\s*\[for subnet in var\.recovery_virtual_networks\[each\.key\]\.subnets : merge\(subnet, \{ id = null \}\)\]'
        $hcl | Should Not Match '(?i)/subscriptions/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        $inputs = Get-Content -Raw -LiteralPath (Join-Path $root 'virtual-network-inputs.tf.txt')
        $inputs | Should Match '(?s)variable\s+"recovery_virtual_networks"\s*\{.*sensitive\s*=\s*true'
        $inputs | Should Match '\^vnet_\[0-9\]\+\$'
    }
}
