<#
.SYNOPSIS
Get user/group objects from Azure AD and store their attributes in CSV. 
Import the CSV to Jira Cloud Assets directly. 

.PARAMETER SaveSettings
Switch to create settings, saving Azure/Jira site information securely.

.PARAMETER SettingsFile
Input settings file.

.PARAMETER ImportCSV
Switch for import mode, importing CSV file to Jira Cloud Assets.

.PARAMETER InputCSV
Input CSV file.

.PARAMETER AttributeMap
CSV column to Assets attribute name mapping.
e.g. @{'id' = 'AzureId'; 'displayName' = 'name'}

.PARAMETER IdentifierColumn
Name of identifier in CSV, e.g. id
This is used to construct AQL to check if object already exists in Assets. 
The AQL is: objectSchema = ${SchemaName} and <Attribute Name> = <Value in CSV>

.PARAMETER AssetsObjectType
Name of object type in Assets.

.PARAMETER JiraDomain
Jira Cloud domain, e.g. kcwong.atlassian.net

.PARAMETER Email
Jira admin user email address.

.PARAMETER APIToken
Admin user's API token. If not provided you will be prompted.

.PARAMETER SchemaName
Name of Assets schema.

.PARAMETER ExportCSV
Switch for export mode, export Azure AD user/group objects to CSV. 

.PARAMETER TenantId
Azure tenant Id. 
1. You can find your tentant id by going to https://portal.azure.com/#home
2. Then click on your subscription.
3. Tenant id is displayed as one of the properties.

.PARAMETER ApplicationId
Azure application id.
1. Go to https://entra.microsoft.com/
2. Click Enterprise apps.
3. Create or select an application. 
4. Application id is displayed as one of the properties.

.PARAMETER ClientSecret
Azure client secret. If not provided you will be prompted.
1. Go to https://entra.microsoft.com/
2. Click App registrations.
3. Create or select an application.
4. Click Certificates & secrets.
5. Click Client secrets tab.
6. Create or copy the value.

.PARAMETER AzureObjectType
Object type to be exported. Currently only supports users|groups. 

.PARAMETER Filter
Optional filter.
See: https://learn.microsoft.com/en-us/graph/aad-advanced-queries

.PARAMETER Attributes
Attributes to be exported. Defaults to @('id','displayName').

.PARAMETER Output
Output CSV filename. Defaults to ${AzureObjectType}.${Timestamp}.csv

.EXAMPLE
PS C:\>.\AzureADToCSV.ps1 -SaveSettings -Output <Path to output settings file>
Encrypt and save Azure AD and Jira Cloud credentials in a file for later use.

.EXAMPLE
PS C:\>.\AzureADToCSV.ps1 -ExportCSV
    -TenantId <Azure tenant id> 
    -ApplicationId <Azure application id> 
    -AzureObjectType users 
    -Attributes @('id', 'displayName') 
Export Azure users to CSV, including attributes id and displayName.

.EXAMPLE
PS C:\>.\AzureADToCSV.ps1 -ExportCSV
    -TenantId <Azure tenant id> 
    -ApplicationId <Azure application id> 
    -AzureObjectType groups 
    -Attributes @('id', 'displayName') 
Export Azure groups to CSV, including attributes id and displayName.

.EXAMPLE
PS C:\>.\AzureADToCSV.ps1 -ExportCSV
    -SettingsFile <Path to settings file>
    -AzureObjectType users 
    -Attributes @('id', 'displayName') 
Using settings file, export Azure users to CSV, including attributes id and displayName.

.EXAMPLE
PS C:\>.\AzureADToCSV.ps1 -ImportCSV 
    -InputCSV <Path to CSV file> 
    -JiraDomain <Domain name>.atlassian.net 
    -Email <Email of admin user> 
    -IdentifierColumn 'id' 
    -SchemaName 'Azure'
    -AttributeMap @{'id' = 'AzureId'; 'displayName' = 'name'}
    -AssetsObjectType 'User'
Import CSV into Assets schema 'Azure' as 'User' objects, with CSV column id mapped to attribute AzureId and column displayName to attribute name. 

.EXAMPLE
PS C:\>.\AzureADToCSV.ps1 -ImportCSV 
    -InputCSV <Path to CSV file> 
    -SettingsFile <Path to settings file>
    -IdentifierColumn 'id' 
    -SchemaName 'Azure'
    -AttributeMap @{'id' = 'AzureId'; 'displayName' = 'name'}
    -AssetsObjectType 'User'
Using settings file, import CSV into Assets schema 'Azure' as 'User' objects, with CSV column id mapped to attribute AzureId and column displayName to attribute name. 

#>
Param (
    [Parameter(Mandatory, ParameterSetName='SaveSettings')]
    [switch] $SaveSettings, 

    [Parameter(Mandatory, ParameterSetName='ImportCSV_Settings')]
    [Parameter(Mandatory, ParameterSetName='ExportCSV_Settings')]
    [string] $SettingsFile,

    [Parameter(Mandatory, ParameterSetName='ImportCSV')]
    [Parameter(Mandatory, ParameterSetName='ImportCSV_Settings')]
    [switch] $ImportCSV,

    [Parameter(Mandatory, ParameterSetName='ImportCSV')]
    [Parameter(Mandatory, ParameterSetName='ImportCSV_Settings')]
    [string] $InputCSV,

    [Parameter(Mandatory, ParameterSetName='ImportCSV')]
    [Parameter(Mandatory, ParameterSetName='ImportCSV_Settings')]
    [hashtable] $AttributeMap,

    [Parameter(Mandatory, ParameterSetName='ImportCSV')]
    [Parameter(Mandatory, ParameterSetName='ImportCSV_Settings')]
    [string] $IdentifierColumn,

    [Parameter(Mandatory, ParameterSetName='ImportCSV')]
    [string] $JiraDomain,
    
    [Parameter(Mandatory, ParameterSetName='ImportCSV')]
    [string] $Email,

    [Parameter(Mandatory, ParameterSetName='ImportCSV')]
    [string] $APIToken,

    [Parameter(Mandatory, ParameterSetName='ImportCSV')]
    [Parameter(Mandatory, ParameterSetName='ImportCSV_Settings')]
    [string] $SchemaName,

    [Parameter(Mandatory, ParameterSetName='ImportCSV')]
    [Parameter(Mandatory, ParameterSetName='ImportCSV_Settings')]
    [string] $AssetsObjectType,
    
    [Parameter(Mandatory, ParameterSetName='ExportCSV')]
    [Parameter(Mandatory, ParameterSetName='ExportCSV_Settings')]
    [switch] $ExportCSV,

    [Parameter(Mandatory, ParameterSetName='ExportCSV')]
    [string] $TenantId,

    [Parameter(Mandatory, ParameterSetName='ExportCSV')]
    [string] $ApplicationId,
    
    [Parameter(ParameterSetName='ExportCSV')]
    [string] $ClientSecret,

    [Parameter(Mandatory, ParameterSetName='ExportCSV')]
    [Parameter(Mandatory, ParameterSetName='ExportCSV_Settings')]
    [ValidateSet('users', 'groups')]
    [string] $AzureObjectType,

    [Parameter(ParameterSetName='ExportCSV')]
    [Parameter(ParameterSetName='ExportCSV_Settings')]
    [string] $Filter,

    [Parameter(ParameterSetName='ExportCSV')]
    [Parameter(ParameterSetName='ExportCSV_Settings')]
    [string[]] $Attributes = @('id', 'displayName'),

    [Parameter(ParameterSetName='ExportCSV')]
    [Parameter(ParameterSetName='ExportCSV_Settings')]
    [Parameter(Mandatory, ParameterSetName='SaveSettings')]
    [string] $Output
)

# Call Invoke-WebRequest without throwing exception on 4xx/5xx 
function WebRequest {
	param (
		[string] $Uri,
		[string] $Method,
		[hashtable] $Headers,
		[object] $Body
	)
	$Response = $null
	try {
		$script:ProgressPreference = 'SilentlyContinue'    # Subsequent calls do not display UI.
		$Response = Invoke-WebRequest -Method $Method -Header $Headers -Uri $Uri -Body $Body
	} catch {
		$Response = @{}
		$Response.StatusCode = $_.Exception.Response.StatusCode.value__
		$Response.content = $_.Exception.Message
	} finally {
		$script:ProgressPreference = 'Continue'            # Subsequent calls do display UI.
	}
	$Response
}

function OAuthLogin {
    $Url = "https://login.microsoftonline.com/${TenantId}/oauth2/token"
    $Headers = @{
        'Content-Type' = 'application/x-www-form-urlencoded';
    }
    $FormData = "grant_type=client_credentials&client_id=${ApplicationId}&client_secret=${ClientSecret}&resource=https://graph.microsoft.com"
    $Resp = WebRequest $Url 'POST' $Headers $FormData
    if ($Resp.StatusCode -eq 200) {
        $Json = $Resp.Content | ConvertFrom-Json
        $Json.access_token
    } else {
        Write-Host $Resp.StatusCode : $Resp.Content
        $Null
    }
}

function ExportAzureObjects {
    $NextUrl = "https://graph.microsoft.com/v1.0/${AzureObjectType}"
    $Headers = @{
        'Authorization' = "Bearer ${OAuthToken}"
    }
    $Body = @{}
    if ($Filter) {
        $Body.'$filter' = $Filter
    }
    $Select = ''
    foreach ($Attribute in $Attributes) {
        $Select += ",${Attribute}"
    }
    if ($Select) {
        $Select = $Select.Substring(1)
        $Body.'$select' = $Select
    }
    $Done = $False
    $Count = 0
    do {
        $Resp = WebRequest $NextUrl 'GET' $Headers $Body
        if ($Resp.StatusCode -eq 200) {
            $Json = $Resp.Content | ConvertFrom-Json
            foreach ($Obj in $Json.value) {
                $Row = [ordered]@{}
                foreach ($Attribute in $Attributes) {
                    $Row."$Attribute" = $Obj."$Attribute"
                }
                $RowObj = New-Object PsObject -Property $Row
	            Export-Csv -Path $Output -Append -NoTypeInformation -InputObject $RowObj
                $Count += 1
            }
            $NextUrl = $Json.'@odata.nextLink'
            $Body = $Null
            $Done = (-not $NextUrl)
        } else {
            Write-Host $Resp.StatusCode : $Resp.Content
            $Done = $True
        }
    } while (-not $Done)
    if ($Count -gt 0) {
        Write-Host "${Count} object(s) written to ${Output}"
    }
}

function GetJiraAuthHeader {
    [hashtable] $Result = @{
		"Content-Type" = "application/json";
		"Accept" = "application/json";
	}
	$Auth = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes($Email + ":" + $APIToken))
	$Result.Authorization = "Basic " + $Auth
	$Result
}

function GetJiraCloudId {
    $Result = $Null
    $Resp = WebRequest "https://${JiraDomain}/_edge/tenant_info" 'GET'
    if ($Resp.StatusCode -eq 200) {
        $Json = $Resp.Content | ConvertFrom-Json
        $Result = $Json.cloudId
    } else {
        Write-Host Unable to retrieve Jira cloud id: $Resp.StatusCode = $Resp.Content
    }
    $Result
}

function GetJiraWorkspaceId {
    param (
        [hashtable] $Headers
    )
    $Result = $null
    $Resp = WebRequest "https://${JiraDomain}/rest/servicedeskapi/assets/workspace" 'GET' $Headers
    if ($Resp.StatusCode -eq 200) {
        $Json = $Resp.Content | ConvertFrom-Json
        $Result = $Json.values[0].workspaceId
    } else {
        Write-Host Unable to retrieve Jira workspace id: $Resp.StatusCode = $Resp.Content
    }
    $Result
}

function CheckAssetObject {
    param (
        [string] $CloudId,
        [string] $WorkspaceId, 
        [hashtable] $Headers, 
        [string] $Id
    )
    $Result = $Null
    $IdentifierAttribute = $AttributeMap.$IdentifierColumn
    $Body = @{
        'qlQuery' = "objectSchema = ${SchemaName} and ${IdentifierAttribute} = ${Id}"
    }
    $Url = "https://api.atlassian.com/ex/jira/${CloudId}/jsm/assets/workspace/${WorkspaceId}/v1/object/aql"
    $Resp = WebRequest $Url 'POST' $Headers ($Body | ConvertTo-Json -Depth 100)
    if ($Resp.StatusCode -eq 200) {
        $Json = $Resp.Content | ConvertFrom-Json
        if ($Json.total -eq 1) {
            $Result = $Json.values[0].id
        }
    }
    $Result
}

function GetObjectSchema {
    param (
        [hashtable] $Headers
    )
    $Result = @{
        'SchemaId' = $Null;
        'Types' = @{};
    }
    $Done = $False
    $StartAt = 0
    # Find schema by name (schema name is unique)
    do {
        $Url = "https://api.atlassian.com/ex/jira/${CloudId}/jsm/assets/workspace/${WorkspaceId}/v1/objectschema/list?startAt=${StartAt}"
        $Resp = WebRequest $Url 'GET' $Headers
        if ($Resp.StatusCode -eq 200) {
            $Json = $Resp.Content | ConvertFrom-Json
            $StartAt += $Json.values.Count
            foreach ($Schema in $Json.values) {
                if ($Schema.name -eq $SchemaName) {
                    $Result.SchemaId = $Schema.id
                    break
                }
            }
            if ($Json.isLast) {
                $Done = $True
            }
        } else {
            Write-Host "Unable to read schema: ${Resp.StatusCode} = ${Resp.Content}"
            $Done = $True
        }
    } while (-not $Done)
    if ($Result.SchemaId) {
        # Get object type
        $Url = "https://api.atlassian.com/ex/jira/${CloudId}/jsm/assets/workspace/${WorkspaceId}/v1/objectschema/$($Result.SchemaId)/objecttypes"
        $Resp = WebRequest $Url 'GET' $Headers
        if ($Resp.StatusCode -eq 200) {
            $Json = $Resp.Content | ConvertFrom-Json
            foreach ($Type in $Json) {
                $Result.Types.$($Type.name) = @{
                    'Id' = $Type.id;
                    'Attributes' = @{};
                }
            }
        } else {
            Write-Host "Unable to read object types: ${Resp.StatusCode} = ${Resp.Content}"
        }
    }
    if ($Result.SchemaId) {
        # Get object attributes
        $Url = "https://api.atlassian.com/ex/jira/${CloudId}/jsm/assets/workspace/${WorkspaceId}/v1/objectschema/$($Result.SchemaId)/attributes?extended=true"
        $Resp = WebRequest $Url 'GET' $Headers
        if ($Resp.StatusCode -eq 200) {
            $Json = $Resp.Content | ConvertFrom-Json
            foreach ($Attribute in $Json) {
                $ObjectType = $Attribute.objectType.name
                $Result.Types.$ObjectType.Attributes.$($Attribute.name) = $Attribute.id
            }
        } else {
            Write-Host "Unable to read attributes: ${Resp.StatusCode} = ${Resp.Content}"
        }
    }
    $Result
}

function ConstructPayload {
    param (
        [object] $CSVRow
    )
    $Result = @{
        'objectTypeId' = $Schema.Types.$AssetsObjectType.Id;
        'attributes' = [System.Collections.ArrayList]::new();
    }
    $Columns = ($CSVRow | Get-Member -MemberType NoteProperty).Name
    foreach ($Column in $Columns) {
        $AttributeName = $AttributeMap.$Column
        $AttributeId = $Schema.Types.$AssetsObjectType.Attributes.$AttributeName
        $AttributeData = @{
            'objectTypeAttributeId' = $AttributeId;
            'objectAttributeValues' = @(
                @{
                    'value' = $CSVRow.$Column;
                }
            );
        }
        [void] $Result.attributes.Add($AttributeData)
    }
    $Result
}

function UpdateObject {
    param (
        [hashtable] $Headers,
        [string] $ObjectId,
        [object] $CsvRow
    )
    $Url = "https://api.atlassian.com/ex/jira/${CloudId}/jsm/assets/workspace/${WorkspaceId}/v1/object/${ObjectId}"
    $Payload = ConstructPayload $CsvRow
    $Resp = WebRequest $Url 'PUT' $Headers ($Payload | ConvertTo-Json -Depth 100)
    if (($Resp.StatusCode -band 200) -eq 200) {
        Write-Host Updated ${ObjectId}
        1
    } else {
        Write-Host Unable to update ${ObjectId}: $Resp.StatusCode = $Resp.Content
        0
    }
}

function CreateObject {
    param (
        [hashtable] $Headers,
        [object] $CsvRow
    )
    $Url = "https://api.atlassian.com/ex/jira/${CloudId}/jsm/assets/workspace/${WorkspaceId}/v1/object/create"
    $Payload = ConstructPayload $CsvRow
    $Resp = WebRequest $Url 'POST' $Headers ($Payload | ConvertTo-Json -Depth 100)
    if (($Resp.StatusCode -band 200) -eq 200) {
        $Json = $Resp.Content | ConvertFrom-Json
        Write-Host Created $Json.id
        1
    } else {
        Write-Host Unable to create: $Resp.StatusCode = $Resp.Content
        0
    }
}

# Main
if ($SaveSettings) {
    Write-Host 'Export settings: '
    $TenantId = Read-Host 'Enter Azure tenant id'
    $ApplicationId = Read-Host 'Enter Azure application id'
    $Secret = Read-Host 'Enter Azure client secret' -AsSecureString
    $JiraDomain = Read-Host 'Enter Jira cloud domain'
    $Email = Read-Host 'Enter Jira user email'
    $Token = Read-Host 'Enter Jira API token' -AsSecureString
    $Cred = @{
        TenantId = $TenantId;
        ApplicationId = $ApplicationId;
        Secret = $Secret;
        JiraDomain = $JiraDomain;
        Email = $Email;
        Token = $Token;
    }
    Export-Clixml -Path $Output -InputObject $Cred
    Write-Host "Settings saved to ${Output}"
    Exit 0
} elseif ($ExportCSV) {
    if ($SettingsFile) {
        $Cred = Import-Clixml -Path $SettingsFile
        $TenantId = $Cred.TenantId
        $ApplicationId = $Cred.ApplicationId
        $ClientSecret = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($Cred.Secret))
    } else {
        if (-not $ClientSecret) {
            $Secret = Read-Host "Enter Client Secret" -AsSecureString
            $ClientSecret = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secret))
        }
    }
    if (-not $Output) {
        $Timestamp = Get-Date -Format 'yyyyMMddHHmmss'
        $Output = "${AzureObjectType}.${Timestamp}.csv"
    }
    $OAuthToken = OAuthLogin
    if ($OAuthToken) {
        ExportAzureObjects
        Exit 0
    } else {
        Write-Host OAuth login failed
        Exit 1
    }
} elseif ($ImportCSV) {
    if ($SettingsFile) {
        $Cred = Import-Clixml -Path $SettingsFile
        $JiraDomain = $Cred.JiraDomain
        $Email = $Cred.Email
        $APIToken = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($Cred.Token))
    } else {
        if (-not $APIToken) {
            $Token = Read-Host "Enter API Token" -AsSecureString
            $APIToken = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($Token))
        }
    }
    $AuthHeader = GetJiraAuthHeader
    $CloudId = GetJiraCloudId
    if (-not $CloudId) {
        return
    }
    $WorkspaceId = GetJiraWorkspaceId $AuthHeader
    if (-not $WorkspaceId) {
        return
    }
    $Schema = GetObjectSchema $AuthHeader
    $ObjectTypeId = $Schema.Types.$AssetsObjectType
    if (-not $ObjectTypeId) {
        Write-Host Unable to find object type id for $AssetsObjectType
        return
    }
    $CSVData = Import-Csv -Path $InputCSV
    $Total = 0
    $Created = 0
    $Updated = 0
    foreach ($CSVRow in $CSVData) {
        $Total += 1
        # Check if object exists
        $Identifier = $CSVRow."${IdentifierColumn}"
        $ObjectId = CheckAssetObject $CloudId $WorkspaceId $AuthHeader $Identifier
        # Create/update object
        if ($ObjectId) {
            Write-Host Updating...
            $Updated += UpdateObject $AuthHeader $ObjectId $CSVRow
        } else {
            Write-Host Creating...
            $Created += CreateObject $AuthHeader $CSVRow
        }
    }
    Write-Host "No. of objects: ${Total}"
    Write-Host "Created: ${Created}"
    Write-Host "Updated: ${Updated}"
    if (($Total -eq 0) -or ($Created + $Updated -eq $Total)) {
        Exit 0
    } else {
        Exit 1
    }
}