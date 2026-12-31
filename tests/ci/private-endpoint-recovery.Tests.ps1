Describe 'Private endpoint recovery template' {
    It 'protects candidates and keeps network, target and DNS references private' {
        $root = Join-Path $PSScriptRoot '..\..\stacks\resource-groups\recovery-templates'
        $hcl = Get-Content -Raw -LiteralPath (Join-Path $root 'private-endpoints.tf.txt')
        $hcl | Should Match 'for_each\s*=\s*toset\(nonsensitive\(keys\(var\.recovery_private_endpoints\)\)\)'
        $hcl | Should Match '(?s)lifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
        $hcl | Should Match 'private_dns_zone_group'
        $hcl | Should Match 'private_connection_resource_id\s*=\s*var\.recovery_private_endpoints'
        $hcl | Should Not Match '(?i)/subscriptions/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        $inputs = Get-Content -Raw -LiteralPath (Join-Path $root 'private-endpoint-inputs.tf.txt')
        $inputs | Should Match '(?s)variable\s+"recovery_private_endpoints"\s*\{.*sensitive\s*=\s*true'
        $inputs | Should Match '\^private_endpoint_\[0-9\]\+\$'
    }
}
