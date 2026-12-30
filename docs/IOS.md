# Sterling on iOS (checked 2026-12-30)

**Path:** build unsigned on a GitHub Mac, sign on the iMac, upload with `asc`. No GitHub secrets needed.

Uploads [need Xcode 26 and the iOS 26 SDK](https://developer.apple.com/news/upcoming-requirements/); the iMac has Xcode 15. Sibling games have archived Godot 4.7.2 this way. The workflow below is an untested draft.

## Steps

**1. Fix the game**
- `_quit()`: hide Quit on iOS too.
- Menu: add a Privacy button (`OS.shell_open("https://sterling.jaybulb.com/privacy")`). Apple requires the link inside the app.
- Keep the HUD and pause button inside `DisplayServer.get_display_safe_area()`.
- Pause on `NOTIFICATION_APPLICATION_FOCUS_OUT`.
- Delay "tap to swim again" by a second so a steering finger doesn't skip the score.
- `--shot`: force `touch`, build the pads and call `_place_pads()`, or screenshots show keyboard hints.
- `site/privacy.html`: say the app collects nothing and the best score stays on the device; deleting the app removes it. Deploy.

**2. Icon:** 1024 px, square corners, no transparency. Copy `icon.svg` to `art/ios_icon.svg`, make the background rect full size with no `rx`, then:

```sh
cd art
qlmanage -t -s 1024 -o . ios_icon.svg
sips -s format jpeg ios_icon.svg.png --out t.jpg
sips -s format png t.jpg --out ios_icon.png && rm t.jpg ios_icon.svg.png
```

**3. Add to `export_presets.cfg`** (the team ID is a placeholder; real signing happens later):

```ini
[preset.2]
name="iOS"
platform="iOS"
runnable=true
export_filter="all_resources"
exclude_filter="docs/*, tools/*, site/*, dist/*, build/*"
export_path="build/ios/Sterling.ipa"

[preset.2.options]
application/export_project_only=true
application/bundle_identifier="com.jaybulb.sterling"
application/app_store_team_id="0000000000"
application/short_version="1.0.0"
application/version="1"
application/targeted_device_family=2
application/additional_plist_content="<key>ITSAppUsesNonExemptEncryption</key><false/>"
icons/icon_1024x1024="res://art/ios_icon.png"
```

**4. Publish the repo**, add the workflow as `.github/workflows/ios.yml`, then run it:

```sh
gh workflow run ios.yml && gh run watch --interval 60
gh run download -n store-ios -D build/store
gh run download -n pictures -D build/pictures
```

**5. Register** (bundle ID and app record don't exist yet):

```sh
asc bundle-ids create --identifier com.jaybulb.sterling --name Sterling --platform IOS
asc web apps create --name "Sterling Duck" --bundle-id com.jaybulb.sterling --sku sterling --platform IOS --auto-rename=false
```

**6. Sign and upload** (`store-sign.py` is in dotfiles; it also makes the profile):

```sh
python3 <dotfiles>/claude/skills/payment/scripts/store-sign.py build/store build/signed
asc builds upload --app APP --ipa build/signed/Sterling-1.0.0.ipa --wait
```

**7. TestFlight on a real iPhone and iPad.** Check frame rate (about 1.2 million coin triangles; see IDEAS.md item 5), heat, touch and the notch.

**8. Listing.** New versions start as `1.0`.

```sh
asc versions update --version-id V --version 1.0.0 --copyright "2026 Jaybulb"
asc apps info edit --app APP --version 1.0.0 --platform IOS --locale en-US --description "..." --keywords "..." --support-url https://sterling.jaybulb.com
asc localizations update --app APP --type app-info --locale en-US --privacy-policy-url https://sterling.jaybulb.com/privacy
asc categories set --app APP --primary GAMES --primary-subcategory-one GAMES_ACTION --primary-subcategory-two GAMES_CASUAL
asc age-rating edit --app APP --all-none
asc apps update --id APP --content-rights DOES_NOT_USE_THIRD_PARTY_CONTENT
asc pricing schedule create --app APP --free --base-territory CAN --start-date YYYY-MM-DD
asc pricing availability edit --app APP --territory CHN --available false
asc web apps medical-device set --app APP --declared false --confirm
asc screenshots upload --app APP --version 1.0.0 --locale en-US --device-type IPHONE_61 --path shots/iphone
asc screenshots upload --app APP --version 1.0.0 --locale en-US --device-type IPAD_PRO_3GEN_129 --path shots/ipad
asc web privacy pull --app 6852204255   # copy its "data not collected" shape to privacy.json
asc web privacy apply --app APP --file privacy.json
asc web privacy publish --app APP --confirm
asc review details-create --version-id V --demo-account-required=false --notes "..." # plus contact fields
```

**9. Submit**

```sh
asc versions attach-build --version-id V --build-id B
asc validate --app APP --version-id V --platform IOS
asc review submit --app APP --version 1.0.0 --platform IOS --build-id B --confirm
```

## Who does what
**Headless:** everything above except the items below.

**Owner:** approve going public and the final submit; test on the devices; type a 2FA code if the `asc web` session has expired (it was live today); accept any new Apple agreement.

## Listing
- **Name:** "Sterling" alone is probably taken. Try "Sterling Duck"; only creating the record proves it.
- **Subtitle:** Dive into a vault of gold
- **Description:** A very rich duck swims in his own vault of gold. You have 90 seconds. Dive for gems, leap through hoops for more time, chain combos and get richer. No ads, no accounts, no purchases. Works offline.
- **Keywords:** duck,gold,swim,dive,coins,arcade,hoops,gems,treasure,3d,score,casual
- **Screenshots:** landscape, no alpha, up to 10. [Required](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications): iPhone 2622x1206, iPad 13 inch 2752x2064.
- **Privacy:** data not collected. **Age rating:** expect 4+.

## Biggest risks
1. **Lookalike (5.2).** A rich cartoon duck in a top hat swimming in gold will remind people of Disney's Scrooge McDuck. Keep the art and story distinct, never use his name or Disney words, and say in review notes that everything is original. A changed hat or monocle would lower the risk.
2. **Thin game (4.2, 4.3b).** One room and one mode can look like a demo. Ship missions, clean dives and Gold Rush from IDEAS.md first, with haptics and saved progress.
3. **Performance (2.1).** Never run on a phone. A slow or hot build gets rejected.
4. **First run of this recipe for Sterling.** Likely snags: the icon, the placeholder team ID, signing on macOS 13 (the script retries).

## Workflow draft

```yaml
name: ios
on: workflow_dispatch
permissions: { contents: read }
env: { GV: "4.7.2" }
jobs:
  app:
    runs-on: macos-15-intel
    timeout-minutes: 40
    steps:
      - uses: actions/checkout@v4
      - name: Godot and iOS template
        run: |
          B=https://github.com/godotengine/godot-builds/releases/download/$GV-stable
          T="$HOME/Library/Application Support/Godot/export_templates/$GV.stable"
          mkdir -p "$T" build/ios
          curl -fsSL -o g.zip $B/Godot_v$GV-stable_macos.universal.zip
          curl -fsSL -o t.zip $B/Godot_v$GV-stable_export_templates.tpz
          unzip -q g.zip -d "$RUNNER_TEMP"
          unzip -qj t.zip templates/ios.zip templates/version.txt -d "$T"
          rm g.zip t.zip
      - name: Xcode project
        run: |
          G="$RUNNER_TEMP/Godot.app/Contents/MacOS/Godot"
          sed -i '' "s/^application\/version=.*/application\/version=\"$GITHUB_RUN_NUMBER\"/" export_presets.cfg
          "$G" --headless --path . --import
          "$G" --headless --path . --export-release iOS build/ios/Sterling.ipa 2>&1 | tee export.log || true
          if grep -E "SCRIPT ERROR|export.*failed" export.log; then exit 1; fi
          test -d build/ios/Sterling.xcodeproj
      - name: Unsigned archive
        run: |
          export DEVELOPER_DIR=$(ls -d /Applications/Xcode_26*.app | sort -V | tail -1)
          A="$RUNNER_TEMP/app.xcarchive"
          xcodebuild archive -quiet -project build/ios/Sterling.xcodeproj -scheme Sterling -configuration Release \
            -destination generic/platform=iOS -archivePath "$A" CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO
          mkdir -p out box
          ditto "$A/Products/Applications" box/Payload
          ditto -c -k box out/iOS.zip
      - uses: actions/upload-artifact@v4
        with: { name: store-ios, path: out }
  pictures:
    runs-on: ubuntu-24.04
    timeout-minutes: 20
    steps:
      - uses: actions/checkout@v4
      - run: |
          sudo apt-get update -qq && sudo apt-get install -y -qq xvfb libgl1-mesa-dri
          curl -fsSL -o g.zip https://github.com/godotengine/godot-builds/releases/download/$GV-stable/Godot_v$GV-stable_linux.x86_64.zip
          unzip -q g.zip -d "$RUNNER_TEMP"
          G="$RUNNER_TEMP/Godot_v$GV-stable_linux.x86_64"
          "$G" --headless --path . --import
          for s in iphone:2622x1206 ipad:2752x2064; do
            out="$PWD/shots/${s%:*}"; mkdir -p "$out"
            timeout 600 xvfb-run -a -s "-screen 0 ${s#*:}x24" "$G" --path . --audio-driver Dummy --resolution ${s#*:} -- --shot="$out"
          done
      - uses: actions/upload-artifact@v4
        with: { name: pictures, path: shots }
```

Screenshots download to `build/pictures/`; use that in place of `shots/` in step 8, and check each for size and alpha.
