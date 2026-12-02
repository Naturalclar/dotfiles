# Link the komorebi window-manager configs into ~/.config.
. "$PSScriptRoot\DotfilesSetup.ps1"

New-DotfilesLink -Path "$env:USERPROFILE\.config\komorebi.json" `
    -Target "$DotfilesRoot\.config\komorebi\.komorebi.json" | Out-Null
New-DotfilesLink -Path "$env:USERPROFILE\.config\komorebi.bar.json" `
    -Target "$DotfilesRoot\.config\komorebi\.komorebi.bar.json" | Out-Null
