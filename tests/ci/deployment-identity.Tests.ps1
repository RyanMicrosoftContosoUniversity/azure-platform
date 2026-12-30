. (Join-Path $PSScriptRoot '..\..\scripts\ci\test-deployment-identity.ps1')

Describe 'Deployment identity access probe' {
    BeforeEach {
        $script:sub='00000000-0000-0000-0000-000000000001'
        $script:probe='11111111-1111-1111-1111-111111111111'
        $script:calls=[System.Collections.Generic.List[object]]::new()
        $script:arm={param($id) @{status=200;id=$id}}
        $script:storage={
            param($method,$uri,$headers,$body)
            $script:calls.Add(@{method=$method;uri=$uri;headers=$headers})
            if($method -eq 'GET' -and $uri -match 'comp=list'){return @{status=200}}
            if($method -eq 'PUT' -and $uri -notmatch 'comp=lease'){return @{status=201;etag='"probe-etag"'}}
            if($method -eq 'PUT' -and $headers['x-ms-lease-action'] -eq 'acquire'){return @{status=201;leaseId=$script:probe}}
            if($method -eq 'GET'){return @{status=200;content='terraform-foundation-identity-probe'}}
            if($method -eq 'PUT' -and $headers['x-ms-lease-action'] -eq 'release'){return @{status=200}}
            if($method -eq 'DELETE'){return @{status=202}}
            throw 'Unexpected request'
        }
        $script:parameters=@{SubscriptionId=$script:sub;ProbeId=$script:probe;ArmGet=$script:arm;StorageRequest=$script:storage}
    }
    It 'reads the dashboard and creates, leases, reads and conditionally deletes only its probe blob' {
        (Test-DeploymentIdentityAccess @script:parameters).allowed | Should Be $true
        $script:calls.Count | Should Be 6
        $script:calls[1].headers['If-None-Match'] | Should Be '*'
        $script:calls[1].uri | Should Match 'pipeline-probes/11111111-1111-1111-1111-111111111111\.probe$'
        $script:calls[2].headers['x-ms-lease-action'] | Should Be 'acquire'
        $script:calls[4].headers['x-ms-lease-action'] | Should Be 'release'
        $script:calls[5].headers['If-Match'] | Should Be '"probe-etag"'
    }
    It 'does not create a blob when ARM or container access fails' {
        $script:parameters.ArmGet={param($id) @{status=403}}
        (Test-DeploymentIdentityAccess @script:parameters).allowed | Should Be $false
        $script:calls.Count | Should Be 0
        $script:parameters.ArmGet=$script:arm
        $script:parameters.StorageRequest={param($method,$uri,$headers,$body) $script:calls.Add(@{method=$method});@{status=403}}
        (Test-DeploymentIdentityAccess @script:parameters).allowed | Should Be $false
        $script:calls.Count | Should Be 1
    }
    It 'releases its lease and deletes only its conditional probe when a read fails' {
        $script:parameters.StorageRequest={
            param($method,$uri,$headers,$body)
            $script:calls.Add(@{method=$method;uri=$uri;headers=$headers})
            if($method -eq 'GET' -and $uri -match 'comp=list'){return @{status=200}}
            if($method -eq 'PUT' -and $uri -notmatch 'comp=lease'){return @{status=201;etag='"probe-etag"'}}
            if($method -eq 'PUT' -and $headers['x-ms-lease-action'] -eq 'acquire'){return @{status=201;leaseId=$script:probe}}
            if($method -eq 'GET'){return @{status=403}}
            if($method -eq 'PUT' -and $headers['x-ms-lease-action'] -eq 'release'){return @{status=200}}
            if($method -eq 'DELETE'){return @{status=202}}
        }
        (Test-DeploymentIdentityAccess @script:parameters).allowed | Should Be $false
        $script:calls[4].headers['x-ms-lease-action'] | Should Be 'release'
        $script:calls[5].headers['If-Match'] | Should Be '"probe-etag"'
    }
    It 'never deletes a pre-existing or unverifiable blob' {
        $script:parameters.StorageRequest={param($method,$uri,$headers,$body) $script:calls.Add(@{method=$method;uri=$uri});if($method -eq 'GET'){@{status=200}}else{@{status=412}}}
        (Test-DeploymentIdentityAccess @script:parameters).allowed | Should Be $false
        @($script:calls | Where-Object method -eq 'DELETE').Count | Should Be 0
    }
    It 'reports an undeleted probe when the create response lacks a usable ETag' {
        $script:parameters.StorageRequest={param($method,$uri,$headers,$body) $script:calls.Add(@{method=$method;uri=$uri});if($method -eq 'GET'){@{status=200}}else{@{status=201}}}
        $result=Test-DeploymentIdentityAccess @script:parameters
        $result.allowed | Should Be $false
        $result.probeName | Should Be 'pipeline-probes/11111111-1111-1111-1111-111111111111.probe'
        @($script:calls | Where-Object method -eq 'DELETE').Count | Should Be 0
    }
}
