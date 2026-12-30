# ABT

A one-game Xbox 360 player for iPhone Duo, built on [XeniOS](https://github.com/xenios-jp/XeniOS).
Unofficial: not made or endorsed by the XeniOS or Xenia projects, Microsoft, or any game company.

It adds to XeniOS:

- a start screen: choose the ISO once, then tap the icon to play
- an icon photo picked on the phone, kept on the phone
- Xbox One, Xbox 360 and PS5 controller layouts
- seven colour looks, or your own colour
- controls kept below the fold when an iPhone Duo is half-folded

No game, game artwork or console files are included. Use a disc image made from a disc you own.

## Building

Open **Actions > Build ABT > Run workflow**. When it finishes, download **ABT** from the
bottom of the run's page. It holds `ABT.ipa`, which has to be signed and
installed with a sideloading tool. Games need JIT.

`files/` holds ABT's own code and icons, `abt.patch` its changes to XeniOS's files, and `XENIOS_COMMIT` the XeniOS version they apply to.

## Status

Not yet compiled or tested on a phone.

## Licence

BSD, like Xenia and XeniOS. See LICENSE.
