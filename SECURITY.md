# Security policy

## Reporting a vulnerability
Please report security problems **privately**: open the **Security** tab of this repository → **Report a vulnerability**. Don't use public posts or the forum for this.

We'll reply as soon as we can and credit you once it's fixed, if you like.

## What this repository does and doesn't do
- No servers, build scripts, CI workflows or third-party dependencies: only Swift source and Xcode project files.
- API keys are typed into the app by the user and stored only in the iPhone's Keychain. They are never part of the code.
- Only the maintainers can merge. Outside changes arrive as Pull Requests and are reviewed (including `project.pbxproj`, where Xcode build scripts could hide) before merging. History on `main` can't be rewritten.

## Keep yourself safe
- **Only download this code from `github.com/andydicknp/freeloona-starter`** or from links on `community.freeloona.org`. Copies elsewhere may have been modified.
- Never paste an API key into the code, an issue or a forum post. If you did, revoke it at your provider right away.
- Set a monthly spending limit with your AI provider.
