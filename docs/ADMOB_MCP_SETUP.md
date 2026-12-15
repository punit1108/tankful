# AdMob MCP setup (Cursor)

Tankful already has AdMob SDK wiring. This connects Cursor to your AdMob account
so the agent can list (and, when Google allows, create) apps and ad unit IDs.

AdMob API is enabled on GCP project `tankful-app-pal`.

## One-time auth (you)

1. Open: https://console.cloud.google.com/apis/credentials?project=tankful-app-pal
2. **Create credentials → OAuth client ID → Desktop app** (name: `admob-mcp`).
   If asked for a consent screen first: External, add `palvaibhav89@gmail.com` as a test user.
3. Download the JSON and save it as:
   `~/.admob-mcp/oauth_client.json`
4. In a terminal:

```sh
npx -y admob-workflows-mcp@0.1.0 auth-setup --client-file "$HOME/.admob-mcp/oauth_client.json"
```

Sign in with **palvaibhav89@gmail.com** (the AdMob owner). Allow access.

5. Restart Cursor (MCP loads at startup). Settings → MCP should show **admob** green.

`~/.cursor/mcp.json` already has the `admob` server entry.

## Then tell the agent

> AdMob MCP signed in — create Tankful Android/iOS apps + rewarded/banner units and wire the IDs.

Until create-API access exists, the MCP returns console steps; paste the `ca-app-pub-…` IDs back and the agent finishes the Flutter dart-defines / Info.plist / Gradle placeholders.
