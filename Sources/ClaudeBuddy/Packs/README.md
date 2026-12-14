# Buddy packs

A buddy pack adds buddies to the app without adding them to this repository. It's a folder of Swift files, usually its own git repository, put in this folder (or symlinked into it). It's compiled into the app with everything else, so its buddies are written exactly like the built-in ones (see [Adding a buddy](../../../CONTRIBUTING.md#adding-a-buddy)).

Everything in this folder except this README is ignored by git. Files in a pack that aren't Swift (README, LICENSE, images) are left out of the build by `Package.swift`.

## Install a pack

```sh
git clone <pack repository> Sources/ClaudeBuddy/Packs/<name>
# or keep it elsewhere and link it in:
ln -s /path/to/pack Sources/ClaudeBuddy/Packs/<name>

scripts/build.sh --install
```

Its buddies appear in **Buddy ▸** after the built-in ones. To remove a pack, delete its folder (or link) and rebuild. If your buddy came from that pack, the app shows Mochi until you put the pack back.

## Write a pack

Besides its buddies (one file each, as in `Character/Buddies/`), a pack has one subclass of `BuddyPack` listing them:

```swift
final class MyPack: BuddyPack {
    override class var buddies: [BuddyCharacter] {
        [
            .init(id: "myBuddy", spec: .myBuddy),
        ]
    }
}
```

The app finds every `BuddyPack` subclass at launch, so nothing else needs registering. Packs are listed in order of class name.

- The `id` is saved in the user's settings, so never change it. Pick one no other pack is likely to use: a buddy whose id is already taken (by a built-in buddy or an earlier pack) is left out.
- Type names share one module with the app and every other pack, so prefix them with the buddy's name (`FizzPalette`, `FizzBody`), as the built-in buddies do.
- Packs build against the app's source, not a stable API. If the app changes a shared type (`CharacterSpec`, `Pose`, `ArmSpec`), the pack may need updating.

## Characters you don't own

Keep buddies of characters owned by someone else (from films, comics, games or TV) in a pack, not in this repository. Drawing a character yourself doesn't change who owns it: the characters and their names stay with their owners, and the MIT license here doesn't cover them. Making a pack for your own use is up to you; if you publish one, say that it's unofficial and not affiliated with the owners, and be ready to take it down if asked.
