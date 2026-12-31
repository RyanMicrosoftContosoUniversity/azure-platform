Describe 'Action group recovery candidates' {
    It 'protects candidates and keeps receiver identities and callbacks private' {
        $root = Join-Path $PSScriptRoot '..\..\stacks\resource-groups\recovery-templates'
        $hcl = Get-Content -Raw -LiteralPath (Join-Path $root 'action-groups.tf.txt')
        $hcl | Should Match 'for_each\s*=\s*toset\(nonsensitive\(keys\(var\.recovery_action_groups\)\)\)'
        $hcl | Should Match '(?s)lifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
        $hcl | Should Not Match '(?i)/subscriptions/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        $inputs = Get-Content -Raw -LiteralPath (Join-Path $root 'action-group-inputs.tf.txt')
        $inputs | Should Match '(?s)variable\s+"recovery_action_groups"\s*\{.*sensitive\s*=\s*true'
        $inputs | Should Match '\^action_group_\[0-9\]\+\$'
    }
}
