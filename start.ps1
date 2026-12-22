<#
Loads Functions
Creates Setup Complete Files
#>

Set-ExecutionPolicy Bypass -Force

iex (irm https://raw.githubusercontent.com/Asia-Express-Food-B-V/OSDeployment/main/menu1.ps1)
iex (irm https://raw.githubusercontent.com/Asia-Express-Food-B-V/OSDeployment/main/functions.ps1)

Write-Host -Foreground Red $GroupTag

<#
if ($GroupTag -eq "Personal"){
    iex (irm https://raw.githubusercontent.com/Asia-Express-Food-B-V/OSDeployment/main/AssignedUser.ps1)
    }

if ($GroupTag -eq "Passwordless"){
    iex (irm https://raw.githubusercontent.com/Asia-Express-Food-B-V/OSDeployment/main/AssignedUser.ps1)
    }
#>

Start-Sleep -Seconds 3

if ($GroupTag -eq "Windows"){
    
    #$OSDModuleResource.OSDCloud.Values.Language = "nl-nl"
    #$OSDModuleResource.StartOSDCloudGUI.updateFirmware = $true
    #$OSDModuleResource.StartOSDCloudGUI.ClearDiskConfirm  = $false
    #$OSDModuleResource.StartOSDCloudGUI.restartComputer  = $false
    #Variables to define the Windows OS / Edition etc to be applied during OSDCloud
    #Set OSDCloud Vars
    
    $Global:MyOSDCloud = [ordered]@{
    Restart = [bool]$False
    RecoveryPartition = [bool]$true
    OEMActivation = [bool]$True
    WindowsUpdate = [bool]$false
    WindowsUpdateDrivers = [bool]$true
    WindowsDefenderUpdate = [bool]$true
    SetTimeZone = [bool]$false
    ClearDiskConfirm = [bool]$False
    ShutdownSetupComplete = [bool]$true
    SyncMSUpCatDriverUSB = [bool]$true
    }
    
    $Product = (Get-MyComputerProduct)
    $OSVersion = 'Windows 11' #Used to Determine Driver Pack
    $OSReleaseID = '26H2' #Used to Determine Driver Pack
    $OSName = 'Windows 11 26H2 x64'
    $OSEdition = 'Pro'
    $OSActivation = 'Retail'
    $OSLanguage = 'nl-nl'
    
    #Launch OSDCloud
    Write-Host "Starting OSDCloud" -ForegroundColor Green
    write-host "Start-OSDCloud -OSName $OSName -OSEdition $OSEdition -OSActivation $OSActivation -OSLanguage $OSLanguage"
    Start-OSDCloud -OSName $OSName -OSEdition $OSEdition -OSActivation $OSActivation -OSLanguage $OSLanguage
    write-host "OSDCloud Process Complete, Running Custom Actions From Script Before Reboot" -ForegroundColor Green
    # Start-OSDCloudGui -Brandname AsiaExpressFood -BrandColor '#ee7e05'
    Start-Sleep -Seconds 3
    Remove-Item -Path c:\OSDCloud\Scripts\SetupComplete\SetupComplete.* -Force
    Remove-Item -Path c:\Windows\Setup\Scripts\SetupComplete.* -Force
    restart-computer
    Exit 0
    }

#WinPE Stuff
if ($env:SystemDrive -eq 'X:') {
    
#Variables to define the Windows OS / Edition etc to be applied during OSDCloud
$Product = (Get-MyComputerProduct)
$OSVersion = 'Windows 11' #Used to Determine Driver Pack
$OSReleaseID = '26H2' #Used to Determine Driver Pack
$OSName = 'Windows 11 26H2 x64'
$OSEdition = 'Enterprise'
$OSActivation = 'Volume'
$OSLanguage = 'nl-nl'


#Set OSDCloud Vars
$Global:MyOSDCloud = [ordered]@{
    Restart = [bool]$False
    RecoveryPartition = [bool]$true
    OEMActivation = [bool]$True
    WindowsUpdate = [bool]$false
    WindowsUpdateDrivers = [bool]$true
    WindowsDefenderUpdate = [bool]$true
    SetTimeZone = [bool]$false
    ClearDiskConfirm = [bool]$False
    ShutdownSetupComplete = [bool]$true
    SyncMSUpCatDriverUSB = [bool]$true
   }

#Used to Determine Driver Pack
$DriverPack = Get-OSDCloudDriverPack -Product $Product -OSVersion $OSVersion -OSReleaseID $OSReleaseID

if ($DriverPack){
    $Global:MyOSDCloud.DriverPackName = $DriverPack.Name
}

#Enable HPIA | Update HP BIOS | Update HP TPM

if (Test-HPIASupport){
    $Global:MyOSDCloud.DevMode = [bool]$True
    $Global:MyOSDCloud.HPTPMUpdate = [bool]$True
    if ($Product -ne '83B2'){$Global:MyOSDCloud.HPIAALL = [bool]$true} #I've had issues with this device and HPIA
    $Global:MyOSDCloud.HPBIOSUpdate = [bool]$true
  
    #Set HP BIOS Settings to what I want:
    iex (irm https://raw.githubusercontent.com/Asia-Express-Food-B-V/OSDeployment/main/Manage-HPBiosSettings.ps1)
    Manage-HPBiosSettings -SetSettings
}
#>

#write variables to console
Write-Output $Global:MyOSDCloud

#Update Files in Module that have been updated since last PowerShell Gallery Build (Testing Only)
#$ModulePath = (Get-ChildItem -Path "$($Env:ProgramFiles)\WindowsPowerShell\Modules\osd" | Where-Object {$_.Attributes -match "Directory"} | select -Last 1).fullname
#import-module "$ModulePath\OSD.psd1" -Force

#Launch OSDCloud
Write-Host "Starting OSDCloud" -ForegroundColor Green
write-host "Start-OSDCloud -OSName $OSName -OSEdition $OSEdition -OSActivation $OSActivation -OSLanguage $OSLanguage"

Start-OSDCloud -OSName $OSName -OSEdition $OSEdition -OSActivation $OSActivation -OSLanguage $OSLanguage

write-host "OSDCloud Process Complete, Running Custom Actions From Script Before Reboot" -ForegroundColor Green

#Copy CMTrace Local:
if (Test-path -path "x:\windows\system32\cmtrace.exe"){
    copy-item "x:\windows\system32\cmtrace.exe" -Destination "C:\Windows\System\cmtrace.exe"
}

$GroupTag | Out-File -FilePath C:\Windows\DeviceType.txt
$assigned | Out-File -FilePath C:\Windows\AssignedUser.txt
#$array | Out-File -FilePath C:\Windows\array.txt



#Save Windows Image on USB 
$OSDCloudUSB = Get-Volume.usb | Where-Object {($_.FileSystemLabel -match 'OSDCloud') -or ($_.FileSystemLabel -match 'BHIMAGE')} | Select-Object -First 1
$DriverPath = "$($OSDCloudUSB.DriveLetter):\OSDCloud\OS\"
if (!(Test-Path $DriverPath)){New-Item -ItemType Directory -Path $DriverPath}
$ImageFileName = Get-ChildItem -Path $DriverPath -Name *.esd
$ImageFileNameDL = Get-ChildItem -Path 'C:\OSDCloud\OS' -Name *.esd 

if($ImageFileName -ne $ImageFileNameDL){
    Remove-Item -Path $DriverPath$ImageFileName -Force
if (!(Test-Path $DriverPath)){New-Item -ItemType Directory -Path $DriverPath}
if (!(Test-Path $DriverPath$ImageFileNameDL)){Copy-Item -Path C:\OSDCloud\OS\$ImageFileNameDL -Destination $DriverPath$ImageFileNameDL -Force}
}
#===================

restart-computer
}
