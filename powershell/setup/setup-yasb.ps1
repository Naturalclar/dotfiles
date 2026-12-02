# Link the yasb status-bar config into the home directory.
. "$PSScriptRoot\DotfilesSetup.ps1"

New-DotfilesLink -Path "$env:USERPROFILE\.yasb" -Target "$DotfilesRoot\.yasb" | Out-Null
