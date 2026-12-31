. (Join-Path $PSScriptRoot '..\..\scripts\inventory\test-state-ownership.ps1')

Describe 'Consolidated Copilot notification stack' {
    BeforeAll {
        $script:root = Join-Path $PSScriptRoot '..\..\stacks\shared-observability\copilot-notifications'
    }

    It 'keeps Fabric-LAW reusable and the notification resource group in a dedicated scope' {
        $main = Get-Content -Raw -LiteralPath (Join-Path $script:root 'main.tf')
        $main | Should Match 'name\s+=\s+var\.workspace_name'
        $main | Should Match 'name\s+=\s+var\.resource_group_name'
        $main | Should Match 'CopilotNotify_CL'
        $main | Should Match 'Monitoring Metrics Publisher'
    }

    It 'preserves the existing Terraform state key and private inputs' {
        $versions = Get-Content -Raw -LiteralPath (Join-Path $script:root 'versions.tf')
        $versions | Should Match 'key\s+=\s+"external-needs-home/copilot-notifications.tfstate"'
        $readme = Get-Content -Raw -LiteralPath (Join-Path $script:root 'README.md')
        $readme | Should Match 'terraform\.tfvars'
        $readme | Should Match 'client-cert\.pem'
    }

    It 'does not leave duplicate Terraform source in the external-needs-home folder' {
        $old = Join-Path $PSScriptRoot '..\..\external-needs-home\copilot-notifications\terraform'
        foreach ($name in @('main.tf','variables.tf','versions.tf','outputs.tf','terraform.tfvars.example')) {
            Test-Path -LiteralPath (Join-Path $old $name) | Should Be $false
        }
        $notice = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '..\..\external-needs-home\copilot-notifications\README.md')
        $notice | Should Match 'canonical Terraform source'
    }
}
