# User Manager (NetUserManager)

`Tools\NetUserManager.exe` is a simple window for managing local Windows accounts. It does the same as the `net user` command, without typing commands. It asks for administrator rights when it starts.

## What it can do
- **List** all local users (click ⟳ to refresh).
- **Change a password**: select the user, type the new password twice, apply. Leaving it empty sets a **blank** password (it asks you to confirm).
- **Rename** a user.
- **Make administrator / remove administrator**: tick or untick *Administrator*. It warns you if you are about to remove admin from the account you are signed in as.
- **Create a new user**: name, password (twice) and an optional *Make administrator* tick box.

## Typical uses
- Client forgot a local account password: sign in with another admin account and set a new one here. If there is no other admin, boot Hiren's BootCD PE (see [[ISOs]]) and use its password reset tools.
- Need a temporary admin account for a job: create one, then delete it when finished.

## Notes
- Works on **local** accounts only. A Microsoft account (an email address login) must be reset online at account.live.com.
- Tell the client the new password and ask them to change it.

Back to [[Tools]].
