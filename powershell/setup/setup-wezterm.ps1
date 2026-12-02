# Link the WezTerm config into the home directory.
. "$PSScriptRoot\DotfilesSetup.ps1"

New-DotfilesLink -Path "$env:USERPROFILE\.wezterm.lua" -Target "$DotfilesRoot\.wezterm.lua" | Out-Null
