# Link the Neovim config into %LOCALAPPDATA%.
. "$PSScriptRoot\DotfilesSetup.ps1"

New-DotfilesLink -Path "$env:USERPROFILE\AppData\Local\nvim" -Target "$DotfilesRoot\.config\nvim" | Out-Null
