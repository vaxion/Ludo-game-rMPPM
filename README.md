# Ludo for reMarkable (AppLoad)

A Ludo board game for the reMarkable Paper Pro Move (and other devices running [AppLoad](https://github.com/asivery/rm-appload)). Two to four players share the tablet, and each colour can be a human or a CPU player.

## Features

- Classic 52-square Ludo board with four colours, start squares and safe squares
- 2 to 4 players; each seat is set to Human, CPU or Off on the menu screen
- CPU players that prefer captures, getting home, leaving the yard and staying safe
- Tap the dice (or the Roll button), then tap a ringed token to move it
- No animations, so it behaves well on e-ink

## Rules

- Roll a 6 to bring a token out of its yard onto your coloured start square.
- Move clockwise around the board, then up your own coloured home column.
- Landing on an opponent sends it back to its yard. Start squares and grey diamond squares are safe.
- A 6, a capture, or getting a token home gives you another roll. Three 6s in a row lose the turn.
- You need the exact roll to reach home.
- The first player to bring all four tokens home wins.

## Requirements

- [xovi](https://github.com/asivery/xovi) with [AppLoad](https://github.com/asivery/rm-appload) installed on the tablet

## Install

1. Download `ludo-v1.0.0.zip` from the [Releases](../../releases) page and unzip it. You get a `ludo` folder.
2. Copy that folder to the tablet at `/home/root/xovi/exthome/appload/`. For example, with the tablet connected by USB and SSH enabled (replace the address if yours differs):

   ```
   scp -r ludo root@10.11.99.1:/home/root/xovi/exthome/appload/
   ```

3. On the tablet, open AppLoad and tap **Reload**. Ludo appears in the list.

To update, delete the old `ludo` folder on the tablet, copy the new one, and tap **Reload**.

## Build from source

The app is a single QML file, `src/main.qml`. AppLoad loads it from a compiled Qt resource file, `ludo/resources.rcc`. After editing the QML, rebuild that file with Qt 6's `rcc` (for example, install `qt6-base-dev-tools` on Debian/Ubuntu):

```
sh src/build.sh
```

Then copy the `ludo` folder to the tablet as described above.

## Repository layout

```
ludo/               The app folder to copy to the tablet
  manifest.json       AppLoad manifest
  icon.png            Launcher icon
  resources.rcc       Compiled resources (contains main.qml)
src/
  main.qml            App source
  application.qrc     Resource list used by build.sh
  build.sh            Rebuilds ludo/resources.rcc
```

## License

MIT. See [LICENSE](LICENSE).
