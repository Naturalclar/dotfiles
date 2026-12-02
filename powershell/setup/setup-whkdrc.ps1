# Link the whkd hotkey config into ~/.config.
. "$PSScriptRoot\DotfilesSetup.ps1"

New-DotfilesLink -Path "$env:USERPROFILE\.config\whkdrc" -Target "$DotfilesRoot\.config\whkdrc" | Out-Null
