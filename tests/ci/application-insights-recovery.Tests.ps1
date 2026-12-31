Describe 'Application Insights recovery template' {
    It 'protects candidates and keeps workspace references private' {
        $root = Join-Path $PSScriptRoot '..\..\stacks\resource-groups\recovery-templates'
        $hcl = Get-Content -Raw -LiteralPath (Join-Path $root 'application-insights.tf.txt')
        $hcl | Should Match 'for_each\s*=\s*toset\(nonsensitive\(keys\(var\.recovery_application_insights\)\)\)'
        $hcl | Should Match '(?m)^\s*workspace_id\s*=\s*var\.recovery_application_insights\[each\.key\]\.workspace_id\s*$'
        $hcl | Should Match '(?s)lifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
        $hcl | Should Not Match '(?i)/subscriptions/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        $inputs = Get-Content -Raw -LiteralPath (Join-Path $root 'application-insights-inputs.tf.txt')
        $inputs | Should Match '(?s)variable\s+"recovery_application_insights"\s*\{.*sensitive\s*=\s*true'
        $inputs | Should Match '\^app_insights_\[0-9\]\+\$'
    }
}
