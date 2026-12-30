function Test-DeploymentIdentityAccess {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$SubscriptionId,
        [string]$ProbeId=([guid]::NewGuid().ToString()),
        [scriptblock]$ArmGet, [scriptblock]$StorageRequest
    )
    $denied=[pscustomobject]@{allowed=$false}
    $subscription=[guid]::Empty;$probe=[guid]::Empty
    if(-not [guid]::TryParse($SubscriptionId,[ref]$subscription) -or -not [guid]::TryParse($ProbeId,[ref]$probe)){return $denied}
    $probeName="pipeline-probes/$($probe.ToString()).probe"
    $account='https://terraformsaeheus2.blob.core.windows.net/tf-state-container'
    $uri="$account/$probeName"
    $created=$false;$leased=$false;$success=$false;$cleanup=$false;$etag=$null;$token=$null
    try {
        if(-not $ArmGet -or -not $StorageRequest){
            $context=(& az account show --query '{id:id,userType:user.type}' -o json --only-show-errors | ConvertFrom-Json -ErrorAction Stop)
            if($LASTEXITCODE -ne 0 -or $context.id -ine $subscription.ToString() -or $context.userType -cne 'servicePrincipal'){return $denied}
        }
        if(-not $ArmGet){
            $ArmGet={param($id,$version)
                $observed=& az rest --method get --url "https://management.azure.com$($id)?api-version=$version" --query id -o tsv --only-show-errors
                if($LASTEXITCODE -ne 0){return @{status=403}}
                @{status=200;id=([string]$observed).Trim()}
            }
        }
        if(-not $StorageRequest){
            $token=& az account get-access-token --resource 'https://storage.azure.com/' --query accessToken -o tsv --only-show-errors
            if($LASTEXITCODE -ne 0 -or -not $token){return $denied}
            $StorageRequest={param($method,$target,$headers,$body)
                $requestHeaders=@{Authorization="Bearer $token";'x-ms-version'='2023-11-03'}
                foreach($key in $headers.Keys){$requestHeaders[$key]=$headers[$key]}
                $response=Invoke-WebRequest -Method $method -Uri $target -Headers $requestHeaders -Body $body -SkipHttpErrorCheck -ErrorAction Stop
                @{status=[int]$response.StatusCode;etag=[string]$response.Headers['ETag'];leaseId=[string]$response.Headers['x-ms-lease-id'];content=[string]$response.Content}
            }
        }
        $group="/subscriptions/$($subscription.ToString())/resourceGroups/dashboards"
        $dashboard="$group/providers/Microsoft.Portal/dashboards/7618d74a-144e-4c58-a008-468223e78176"
        foreach($target in @(@($group,'2021-04-01'),@($dashboard,'2022-12-01-preview'))){
            $resource=& $ArmGet $target[0] $target[1]
            if($resource.status -ne 200 -or ([string]$resource.id).TrimEnd('/') -ine $target[0]){return $denied}
        }
        $listing=& $StorageRequest 'GET' "$($account)?restype=container&comp=list&maxresults=1" @{} $null
        if($listing.status -ne 200){return $denied}
        $put=& $StorageRequest 'PUT' $uri @{'x-ms-blob-type'='BlockBlob';'If-None-Match'='*'} 'terraform-foundation-identity-probe'
        if($put.status -ne 201){return $denied}
        $created=$true;$etag=[string]$put.etag
        if(-not $etag){throw 'Probe creation did not return an ETag.'}
        $lease=& $StorageRequest 'PUT' "$($uri)?comp=lease" @{'x-ms-lease-action'='acquire';'x-ms-lease-duration'='15';'x-ms-proposed-lease-id'=$probe.ToString()} ''
        if($lease.status -ne 201 -or $lease.leaseId -ine $probe.ToString()){throw 'Probe lease unavailable.'}
        $leased=$true
        $read=& $StorageRequest 'GET' $uri @{'x-ms-lease-id'=$probe.ToString()} $null
        if($read.status -ne 200 -or $read.content -cne 'terraform-foundation-identity-probe'){throw 'Probe read failed.'}
        $success=$true
    } catch { $success=$false }
    finally {
        if($created -and $etag){
            try {
                if($leased){
                    $released=& $StorageRequest 'PUT' "$($uri)?comp=lease" @{'x-ms-lease-action'='release';'x-ms-lease-id'=$probe.ToString()} ''
                    if($released.status -ne 200){$success=$false} else {$leased=$false}
                }
                $headers=@{'If-Match'=$etag};if($leased){$headers['x-ms-lease-id']=$probe.ToString()}
                $deleted=& $StorageRequest 'DELETE' $uri $headers $null
                $cleanup=($deleted.status -eq 202)
            } catch { $cleanup=$false }
        }
        $token=$null
    }
    [pscustomobject]@{allowed=($success -and $cleanup);probeName=if($created -and -not $cleanup){$probeName}else{$null}}
}
