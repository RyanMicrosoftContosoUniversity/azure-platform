Describe 'Smart-detector alert recovery candidates' {
    It 'protects candidates and keeps scopes and action groups private' {
        $root = Join-Path $PSScriptRoot '..\..\stacks\resource-groups\recovery-templates'
        $hcl = Get-Content -Raw -LiteralPath (Join-Path $root 'smart-detector-alerts.tf.txt')
        $hcl | Should Match 'for_each\s*=\s*toset\(nonsensitive\(keys\(var\.recovery_smart_detector_alerts\)\)\)'
        $hcl | Should Match '(?s)lifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
        $hcl | Should Not Match '(?i)/subscriptions/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        $inputs = Get-Content -Raw -LiteralPath (Join-Path $root 'smart-detector-alert-inputs.tf.txt')
        $inputs | Should Match '(?s)variable\s+"recovery_smart_detector_alerts"\s*\{.*sensitive\s*=\s*true'
        $inputs | Should Match '\^alert_\[0-9\]\+\$'
    }
}
