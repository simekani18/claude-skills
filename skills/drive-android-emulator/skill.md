---
name: drive-android-emulator
description: "Drive any already-installed Android app on an emulator or device programmatically with Appium (UiAutomator2) — tap, type, inspect the view hierarchy, screenshot — and record before/after screen videos with adb. Use when asked to automate an Android app, reproduce a UI bug, capture a before/after demo/clip of a fix, or produce GIFs/videos for a PR. App-agnostic: discover the app's package and selectors at runtime."
---

# Drive Android Emulator (Appium + recording)

Android counterpart to `drive-ios-simulator`. A reusable harness to **drive an already-installed Android app** (tap/type/inspect) and **record screen video**. App-agnostic — you discover the target's package and its on-screen elements at runtime.

Typical job: reproduce a UI bug and capture a **before/after** clip of a fix.

## When to Use

- "Automate / tap through / drive the Android app on the emulator"
- "Reproduce this UI bug" or "confirm the fix works in the real app"
- "Record a before/after video/GIF of this change"

For *building* the app, run the project's Gradle build first; this skill assumes a built APK is (or will be) installed on a running emulator/device.

## Prerequisites (check first)

```bash
which adb && adb devices                              # a device/emulator listed as "device"
which appium && appium --version                      # Appium 3.x
appium driver list --installed | grep uiautomator2    # UiAutomator2 driver
which node                                            # Node 18+
which ffmpeg                                           # only for GIF conversion
```

Missing bits:
- Driver: `appium driver install uiautomator2`
- No emulator running: `emulator -list-avds` then `emulator -avd <name> &` (or launch from Android Studio). `emulator` lives in `$ANDROID_HOME/emulator`.

## Step 1 — Identify the device + app

```bash
SERIAL=$(adb devices | awk 'NR>1 && $2=="device"{print $1; exit}')
# Find the app package (grep your app/bank/vendor name):
adb -s "$SERIAL" shell pm list packages | grep -iE "<your-app-name>"
PKG=<the.package.name>
# Its launchable activity (for cold launch):
adb -s "$SERIAL" shell cmd package resolve-activity --brief "$PKG" | tail -1
```

Set `SERIAL`, `PKG` (and `ACTIVITY` if you need a cold launch). Launch: `adb -s "$SERIAL" shell monkey -p "$PKG" 1` or `adb shell am start -n "$PKG/$ACTIVITY"`.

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

## Step 4 — The `drive.mjs` helper (Android)

Runs a list of actions from JSON, then dumps a compact list of actionable elements (resource-id / content-desc / text) with center coordinates, and saves a screenshot. Drive incrementally: run → read → add next action.

```javascript
import { remote } from 'webdriverio'
import fs from 'fs'

const actionsFile = process.argv[2]
const actions = actionsFile && fs.existsSync(actionsFile) ? JSON.parse(fs.readFileSync(actionsFile,'utf8')) : []

const driver = await remote({
  hostname: '127.0.0.1', port: 4723, path: '/', logLevel: 'error',
  capabilities: {
    platformName: 'Android',
    'appium:automationName': 'UiAutomator2',
    'appium:udid': process.env.SERIAL,
    'appium:appPackage': process.env.PKG,
    'appium:appActivity': process.env.ACTIVITY,   // omit to attach to the current activity
    'appium:noReset': true,                        // preserve login/session
    'appium:dontStopAppOnReset': true,
    'appium:newCommandTimeout': 600
  }
})

async function tapXY(x,y){
  await driver.action('pointer',{parameters:{pointerType:'touch'}})
    .move({x:Math.round(x),y:Math.round(y)}).down().pause(60).up().perform()
}

for (const a of actions) {
  try {
    if (a.sleep) await new Promise(r=>setTimeout(r,a.sleep))
    else if (a.tapId) { const el=await driver.$(`//*[@resource-id="${a.tapId}"]`); await el.waitForExist({timeout:8000}); await el.click() }
    else if (a.tap)  { const el=await driver.$(`~${a.tap}`); await el.waitForExist({timeout:8000}); await el.click() }        // content-desc (accessibility id)
    else if (a.tapText) { const el=await driver.$(`//*[@text="${a.tapText}"]`); await el.waitForExist({timeout:8000}); await el.click() }
    else if (a.tapXY) await tapXY(a.tapXY[0], a.tapXY[1])
    else if (a.type) await driver.$('//*[@focused="true"]').then(el=>el.setValue(String(a.type)))
    console.log('OK', JSON.stringify(a)); await new Promise(r=>setTimeout(r,700))
  } catch(e){ console.log('FAIL', JSON.stringify(a), '->', e.message.split('\n')[0]) }
}

fs.writeFileSync(process.env.SHOT || 'screen.png', Buffer.from(await driver.takeScreenshot(),'base64'))

const src = await driver.getPageSource()
const attr=(t,a)=>{const m=t.match(new RegExp(`${a}="([^"]*)"`));return m?m[1]:''}
const out=[]
for (const tag of (src.match(/<[a-zA-Z0-9.]+[^>]*bounds="\[[^"]*\]"[^>]*\/?>/g)||[])) {
  const cls=(tag.match(/<([a-zA-Z0-9.]+)/)||[])[1]||''
  const txt=attr(tag,'text')||attr(tag,'content-desc')||attr(tag,'resource-id')
  const b=(attr(tag,'bounds').match(/\[(\d+),(\d+)\]\[(\d+),(\d+)\]/)||[]).slice(1).map(Number)
  const clickable=attr(tag,'clickable')==='true'
  if (txt && b.length===4)
    out.push(`${(cls.split('.').pop()||'').padEnd(14)} cx=${(b[0]+b[2])/2|0} cy=${(b[1]+b[3])/2|0} ${clickable?'*':' '} [${txt.slice(0,55)}]`)
}
console.log('=== ELEMENTS ('+out.length+') ===\n'+[...new Set(out)].join('\n'))
await driver.deleteSession()
```

Run: `echo '[]' > act.json && SHOT=/tmp/screen.png node drive.mjs act.json` (empty = just inspect).

## Step 5 — Discover selectors, then navigate

- Prefer **resource-id** (`{"tapId":"com.app:id/some_id"}`) — most stable. Shown in the element dump.
- **content-desc** = accessibility id → `{"tap":"contentDesc"}`.
- **text** → `{"tapText":"Visible Text"}`.
- Duplicate/list items → tap **center coordinates** (`{"tapXY":[cx,cy]}`) from the dump (`*` marks clickable). Android coords are in **pixels**.

Grammar: `{"tapId":"pkg:id/x"}`, `{"tap":"contentDesc"}`, `{"tapText":"text"}`, `{"tapXY":[x,y]}`, `{"type":"12345"}`, `{"sleep":ms}`.

## Critical gotchas

- **The screenshot is ground truth, not the view hierarchy.** A `View.GONE`/`INVISIBLE` view is usually dropped from the dump, but text on a still-attached-but-hidden view can mislead — confirm with the screenshot (`Read` the PNG).
- **Reinstalling can reset login state.** `adb install -r` keeps data, but a clean install (`-r` after uninstall, or a signature change) drops you to login — be ready to re-enter credentials via `tapText`/keypad.
- View a saved screenshot by `Read`-ing the PNG path.

## Step 6 — Record screen video (adb)

`adb shell screenrecord` records natively. **Hard limits: 180 s max, stops on rotation, no audio.** Record in background, stop with SIGINT, then pull:

```bash
adb -s "$SERIAL" shell screenrecord --bit-rate 6000000 /sdcard/demo.mp4 &
REC=$!
# ...drive the sequence with node drive.mjs...
kill -INT "$REC"; sleep 2                         # let screenrecord flush
adb -s "$SERIAL" pull /sdcard/demo.mp4 /tmp/demo.mp4
adb -s "$SERIAL" shell rm /sdcard/demo.mp4
```

Record a clean "story": reset to a neutral state, start recording, then drive with deliberate `sleep`s so each state is readable.

## Before/after recipe (for a fix)

1. Build the **pre-fix** APK, install, record → *before*.
   `./gradlew :app:assemble<Variant>` → `adb install -r app/build/outputs/apk/.../app-*.apk`
2. Apply the fix (or `git stash pop`), rebuild, install, record → *after*.
3. Drive the **identical sequence** both times so the only variable is the fix.

Stash trick to get the pre-fix binary while keeping your change: `git stash push -- <changed files>`, build, then `git stash pop`.

## Convert to GIF (optional, for PRs)

```bash
ffmpeg -y -i in.mp4 -vf "fps=12,scale=360:-1:flags=lanczos,palettegen=stats_mode=diff" pal.png
ffmpeg -y -i in.mp4 -i pal.png -lavfi "fps=12,scale=360:-1:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=3" out.gif
```

## Embedding media in a GitHub PR — the reality

- **Videos only inline-play via GitHub's web `user-attachments` upload** (drag-drop). No public API / `gh` command for it → the mp4 step is manual (open PR, Edit, drag file in).
- **Images/GIFs render from any URL** (`![](...)`), incl. committed-to-repo files via `.../raw/<branch>/<path>` (camo-proxied, works in private repos for members) — but that **adds files/branches to the repo**; confirm before doing it.
- Net: for a no-touch-the-repo result, hand back the GIF/mp4 and let the user drag it in.

## Cleanup

```bash
pkill -f "appium --address"
adb -s "$SERIAL" shell rm -f /sdcard/demo.mp4 2>/dev/null
```
