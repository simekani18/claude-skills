---
name: drive-ios-simulator
description: "Drive any already-installed iOS Simulator app programmatically with Appium (XCUITest) — tap, type, inspect the accessibility tree, screenshot — and record before/after screen videos with simctl. Use when asked to automate an iOS app on the simulator, reproduce a UI bug, capture a before/after demo/clip of a fix, or produce GIFs/videos for a PR. App-agnostic: discover the app's bundle id and selectors at runtime."
---

# Drive iOS Simulator (Appium + recording)

A reusable harness to **drive an already-installed iOS Simulator app** (tap/type/inspect) and **record screen video**. Nothing here is app-specific — you discover the target's bundle id and its on-screen elements at runtime.

Typical job: reproduce a UI bug and capture a **before/after** clip of a fix (build the pre-fix binary, record; build the fixed binary, record; hand back videos/GIFs).

## When to Use

- "Automate / tap through / drive the app on the simulator"
- "Reproduce this UI bug" or "confirm the fix works in the real app"
- "Record a before/after video/GIF of this change" (for a PR, ticket, or demo)

For *building* the app, use the project's build skill first; this skill assumes a built `.app` is (or will be) installed on a booted simulator.

## Prerequisites (check first)

```bash
which appium && appium --version                 # Appium 3.x
appium driver list --installed | grep xcuitest   # xcuitest driver
which node                                        # Node 18+
xcrun simctl list devices booted                 # a booted simulator
which ffmpeg                                      # only needed for GIF conversion
```

If `appium`/driver missing: `npm i -g appium && appium driver install xcuitest`.

## Step 1 — Identify the target simulator + app

```bash
UDID=$(xcrun simctl list devices booted | grep -oE "[0-9A-F-]{36}" | head -1)
# Find the app's bundle id (grep your app name / bank / vendor):
xcrun simctl listapps "$UDID" | grep -iE "CFBundleIdentifier|<your-app-name>"
```

Set `UDID` and `BUNDLE_ID` — every step below uses them.

## Step 2 — Start the Appium server (background)

```bash
appium --address 127.0.0.1 --port 4723 --base-path / --log-level info > /tmp/appium.log 2>&1 &
sleep 2
curl -s http://127.0.0.1:4723/status   # expect {"value":{"ready":true,...}}
```

## Step 3 — Install the WebDriver client (once)

```bash
cd "$WORKDIR" && npm init -y >/dev/null 2>&1 && npm install webdriverio@9
```

## Step 4 — The `drive.mjs` helper

Write this once. It runs a list of actions from a JSON file, then dumps a **compact list of actionable elements with center coordinates** and saves a screenshot. Drive the flow incrementally: run → read elements/screenshot → add the next action.

```javascript
import { remote } from 'webdriverio'
import fs from 'fs'

const actionsFile = process.argv[2]
const actions = actionsFile && fs.existsSync(actionsFile) ? JSON.parse(fs.readFileSync(actionsFile,'utf8')) : []

const driver = await remote({
  hostname: '127.0.0.1', port: 4723, path: '/', logLevel: 'error',
  capabilities: {
    platformName: 'iOS',
    'appium:automationName': 'XCUITest',
    'appium:udid': process.env.UDID,
    'appium:bundleId': process.env.BUNDLE_ID,
    'appium:noReset': true,            // preserve login/registration
    'appium:newCommandTimeout': 600,
    'appium:usePrebuiltWDA': true      // set false on the very first run (builds WDA, ~2-4 min)
  }
})

async function tapXY(x,y){
  await driver.action('pointer',{parameters:{pointerType:'touch'}})
    .move({x:Math.round(x),y:Math.round(y)}).down().pause(60).up().perform()
}

for (const a of actions) {
  try {
    if (a.sleep) await new Promise(r=>setTimeout(r,a.sleep))
    else if (a.tap) { const el=await driver.$(`~${a.tap}`); await el.waitForExist({timeout:8000}); await el.click() }        // by accessibility id
    else if (a.tapLabel) { const el=await driver.$(`-ios predicate string:label == "${a.tapLabel}" OR name == "${a.tapLabel}"`); await el.waitForExist({timeout:8000}); await el.click() }
    else if (a.tapXY) await tapXY(a.tapXY[0], a.tapXY[1])
    else if (a.type) await driver.keys(String(a.type).split(''))
    console.log('OK', JSON.stringify(a)); await new Promise(r=>setTimeout(r,700))
  } catch(e){ console.log('FAIL', JSON.stringify(a), '->', e.message.split('\n')[0]) }
}

fs.writeFileSync(process.env.SHOT || 'screen.png', Buffer.from(await driver.takeScreenshot(),'base64'))

const src = await driver.getPageSource()
const attr=(t,a)=>{const m=t.match(new RegExp(`${a}="([^"]*)"`));return m?m[1]:''}
const out=[]
for (const tag of (src.match(/<XCUIElementType[^>]*>/g)||[])) {
  const type=(tag.match(/<XCUIElementType(\w+)/)||[])[1]||''
  const txt=attr(tag,'name')||attr(tag,'label')||attr(tag,'value')
  const x=+attr(tag,'x'),y=+attr(tag,'y'),w=+attr(tag,'width'),h=+attr(tag,'height')
  if (txt && /Button|Cell|StaticText|TextField|SecureTextField|Switch|SegmentedControl/.test(type) && w>0 && h>0)
    out.push(`${type.padEnd(16)} cx=${x+w/2|0} cy=${y+h/2|0}  [${txt.slice(0,55)}]${attr(tag,'traits')?' {'+attr(tag,'traits')+'}':''}`)
}
console.log('=== ELEMENTS ('+out.length+') ===\n'+[...new Set(out)].join('\n'))
await driver.deleteSession()
```

Run it:

```bash
echo '[]' > act.json                                   # empty = just inspect current screen
SHOT=/tmp/screen.png node drive.mjs act.json
```

## Step 5 — Discover selectors, then navigate

- Prefer **accessibility ids** (`{"tap":"someAccessibilityID"}`) — stable across layouts. The element dump shows them in `[...]`.
- When several elements share the same id (e.g. list rows), tap by **center coordinates** (`{"tapXY":[cx,cy]}`) from the dump. Coordinates are in **points** (not pixels).
- Fall back to `{"tapLabel":"Visible Text"}` for buttons/tabs.
- Segmented controls expose each segment as a `Button` with its label — tap the segment directly.

Action grammar: `{"tap":"accId"}`, `{"tapLabel":"text"}`, `{"tapXY":[x,y]}`, `{"type":"12345"}`, `{"sleep":ms}`.

## Critical gotchas

- **First WDA build is slow** (2-4 min) and builds/installs WebDriverAgent. Use `usePrebuiltWDA:false` once, then `true`.
- **The screenshot is ground truth, not the accessibility tree.** Hidden views (e.g. an alert that was dismissed by toggling state) often keep their **label text in the XML** even when `isHidden`. Never conclude "the banner is showing" from a page-source text match — verify with the screenshot (`Read` the PNG).
- **Reinstalling the app resets login state.** `simctl install` over the same bundle id usually keeps the data container, but a fresh build can drop you back to a passcode/login screen — be ready to re-enter it (tap the keypad digits via `tapLabel`).
- View a saved screenshot by `Read`-ing the PNG path; it renders inline.

## Step 6 — Record screen video

`simctl` has no tap command (that's why Appium/WDA is needed), but it records natively. Run in background and finalize with **SIGINT** (a hard kill corrupts the file):

```bash
xcrun simctl io "$UDID" recordVideo --codec h264 --force /tmp/demo.mp4 > /tmp/rec.log 2>&1 &
REC=$!
# ...drive the sequence with node drive.mjs (put demo taps + sleeps in one actions file)...
kill -INT "$REC"; sleep 2      # SIGINT so the moov atom is written
```

Record a clean "story": reset to a neutral state, start recording, then drive the toggle/steps with deliberate `sleep`s so each state is on screen long enough to read.

## Before/after recipe (for a fix)

1. Build the **pre-fix** binary to a dedicated DerivedData, install, record → *before*.
   `xcodebuild ... -derivedDataPath /tmp/DD-before build` then
   `xcrun simctl install "$UDID" /tmp/DD-before/Build/Products/*-iphonesimulator/<App>.app`
2. Apply the fix (or `git stash pop`), build to `/tmp/DD-after`, install, record → *after*.
3. Drive the **identical sequence** both times so the only variable is the fix.

Stash trick to get the pre-fix binary while keeping your change: `git stash push -- <changed files>`, build, then `git stash pop`.

## Convert to GIF (optional, for PRs)

```bash
ffmpeg -y -i in.mp4 -vf "fps=12,scale=360:-1:flags=lanczos,palettegen=stats_mode=diff" pal.png
ffmpeg -y -i in.mp4 -i pal.png -lavfi "fps=12,scale=360:-1:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=3" out.gif
```
A phone-screen clip at 360px/12fps lands ~200-300 KB.

## Embedding media in a GitHub PR — the reality

- **Videos only inline-play via GitHub's web `user-attachments` upload** (drag-drop in the browser). There is **no public API / `gh` command** for it; scripting the internal upload needs a browser session cookie. So the mp4 step is manual: open the PR, Edit description, drag the file in.
- **Images/GIFs render from any URL** (`![](...)`), including committed-to-repo files via `.../raw/<branch>/<path>` (camo-proxied, works in private repos for members). This is automatable — but it **adds files/branches to the repo**, which many people don't want. Confirm before doing it.
- Net: for a no-touch-the-repo result, hand back the GIF/mp4 and let the user drag it in. For a fully-automated result they've okayed, host a GIF on a throwaway branch and embed by raw URL.

## Cleanup

```bash
pkill -f "appium --address"        # stop the server
# (WDA stays installed on the sim; harmless. Delete throwaway media branches if you made any.)
```
