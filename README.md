# ios-game-mods

**[⬇ Releases (ModMenu dylibs)](https://github.com/MangoMods-code/MangoMods-IOSTweaks/releases)**

Releases contain only the mod menu (`ModMenu-<game>.dylib` + `mods-<game>.json`),
never game IPAs. Inject the dylib into **your own decrypted IPA** with Sideloadly,
Feather, ESign, or `scripts/inject.sh` (macOS), then sign and install.

Mod menus for single-player iOS games on a **non-jailbroken** device. GitHub
Actions builds a menu dylib, injects it into a decrypted IPA, and uploads an
unsigned modded IPA. You sign and install it yourself (Mango Signer, SideStore,
AltStore).

## Pipeline

```
games/<game>/*.mm + core/*.mm ──clang (macOS runner)──▶ ModMenu.dylib
decrypted .ipa ──insert_dylib + Info.plist tweaks──▶ <game>-modded.ipa (unsigned)
                                                   └─▶ sign ─▶ install
```

Every push to `main` builds the dylib and updates the `<game>-latest` release.
Building a full modded IPA happens in a separate **private** repo that checks out
this one, so no game files ever touch this public repo. Never commit IPAs
(`.gitignore` blocks `*.ipa`).

## What's in the menu

| Feature | How it works | Works in any Unity game? |
|---|---|---|
| Game speed slider | `UnityEngine.Time.set_timeScale` via `il2cpp_runtime_invoke` | Yes |
| Dump IL2CPP | Walks every class, field and method and writes `Documents/il2cpp_dump.txt` with field offsets and method RVAs | Yes |
| Config mods | Each entry in `mods.json` becomes a button that calls a static or singleton method with int, float or bool args | Yes, once you fill in names |
| File sharing | The IPA is patched with `UIFileSharingEnabled`, so Documents shows up in the Files app and in Windows' Apple Devices app | Yes |

## Constraints of a non-jailbroken device (iOS 27, iPhone 17 Pro Max)

1. **You need a decrypted IPA.** App Store binaries are FairPlay-encrypted, and
   you can't decrypt one without a jailbroken device. `inject.sh` checks
   `cryptid` and stops with an error if the binary is still encrypted.
2. **No inline hooking.** Substrate, ElleKit and Dobby inline hooks rewrite code
   pages. Under stock code signing that crashes unless JIT is available, and a
   sideloaded app doesn't get JIT. So this repo doesn't hook functions. It uses
   these instead:
   - **IL2CPP runtime API calls** (`il2cpp_runtime_invoke`): call the game's own
     methods, such as add-resource or set-value methods. This is what the
     config mods do.
   - **Data edits**: read and write object fields using offsets from the dump.
   - **Pointer swaps** (not built yet): IL2CPP vtables and
     `MethodInfo::methodPointer` sit in writable memory, so you can redirect
     virtual calls and reflection or `runtime_invoke` calls. Direct native
     calls still bypass this.
   - **Static binary patches** (not built yet): patch bytes in `UnityFramework`
     before signing. The new signature covers the patched bytes, so it runs,
     but the patch is always on and can't be toggled.
3. **Signing**: sign the output IPA like any other sideloaded app. With a free
   Apple ID, apps expire after 7 days and you're limited to 3 apps.

## Fallout Shelter as the test game

- It's a Unity game, so the iOS build is IL2CPP. Look for
  `Frameworks/UnityFramework.framework` and
  `Data/Managed/Metadata/global-metadata.dat`.
- Suggested order:
  1. Build and install, then check that the **M** button appears and the
     game-speed slider works. Some timers may run on wall-clock time, so speed
     might not affect them. That's fine for this test.
  2. Tap **Dump IL2CPP**, then copy `il2cpp_dump.txt` to your PC through Files
     or Apple Devices. Search it for resource, caps or lunchbox classes and
     their singletons.
  3. Add entries to `mods.json`. You don't need to rebuild: drop an edited
     `mods.json` into the app's Documents folder and it overrides the bundled
     one.
- **Easiest route for resources:** the save file. Saves (`Vault*.sav`) are
  AES-CBC-encrypted JSON, and community editors such as
  [FOSE](https://github.com/goobycorp/fose) handle the format. With file
  sharing enabled you can pull a save, edit it on your PC and push it back,
  with no code at all.

## Add a new game

```
games/<name>/Game.mm     # optional: MM_RegisterGameMods() with custom buttons
games/<name>/mods.json   # config-driven buttons
```

The core code doesn't depend on any game, so any Unity IL2CPP title works the
same way. Games that aren't Unity need different tooling.
