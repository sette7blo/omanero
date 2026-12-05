# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the
project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [v0.9.2] - 2026-12-05

### Security
- When the wallet service stops answering, the idle grace for a restore now needs the
  same evidence as when it answers: its last answer showed its own height rising within
  the last five minutes, far below the chain height for now, and not synced. A missing
  or stale height locks at the idle limit. Both paths use one check. Reported in the
  marketplace review.

## [v0.9.1] - 2026-12-05

### Security
- The idle grace for a restore no longer depends on the node. It applies only while the
  wallet's own height is rising and far below the chain height the built-in block times
  give for now, so a synced wallet following new blocks locks on time even if a node
  claims more blocks. The node can only end the grace sooner. Reported in the
  marketplace review.

## [v0.9.0] - 2026-12-05

### Security

- Idle auto-lock no longer waits on the node's height. A wallet still scanning a
  restore stays open only while its own height keeps rising, and at most 12 hours past
  the idle limit, so a node that claims more blocks cannot keep an idle wallet open.
  The node is asked before the wallet lock is taken, so a slow node no longer delays
  Lock. Reported in the marketplace review.
- Loading the plugin never installs packages. The panel says what is missing and shows
  the installer, which asks before it installs anything when run in a terminal; pacman
  is no longer run with `--noconfirm`. Reported in the marketplace review.
- The browser extension for X and GitHub is off until you turn it on in Settings or
  with `omanero browser on`; setup no longer touches browser profiles. Installs that
  already have it keep it until it is turned off. Reported in the marketplace review.

## [v0.8.3] - 2026-12-05

### Fixed

- A new wallet's restore height is a whole number again. v0.8.2 could show and store
  it with a trailing `.0`.

## [v0.8.2] - 2026-12-05

### Security

- A restore height given as a date no longer comes from the node. The node's
  answers are not authenticated, so one that lied could start the restore after the
  wallet's first payments and leave them out of its history. The date is now turned
  into a height from block times built into omanero, starting three days early
  (ten on stagenet). A new wallet's height is the lower of that estimate and the
  node's, so a node cannot raise it either. Reported in the marketplace review.

## [v0.8.1] - 2026-12-01

### Changed

- The README screenshots and the marketplace preview show the redesigned panel,
  with a new one of home and one of the payment review. The README describes the
  home screen and its pages.

## [v0.8.0] - 2026-12-01

### Changed

- The panel is redesigned around a home screen: the balance on a card, with a status
  dot for synced, syncing or node unreachable and what is still on the way; big Send
  and Receive buttons; the last four payments; a link to tip plugin authors. A tip
  found on the page in front, or a payment link, shows on home as one row.
- Send, Receive, History and Tip authors are pages with a back button. Esc and 0 go
  back home; 1 to 4 still open the pages.
- Send checks while you type: what kind of address it is, or why it will not do, and
  an amount above what you can spend. Max sits beside the amount.
- The review shows the amount large and the address in groups of four, its first and
  last groups bright for comparing, with fee and total aligned.
- Receive always shows the QR code, with the address under it and Copy address as the
  main button. Subaddresses are picked from a list, and New address opens the label field.
- History is grouped by day, with a mark for money in and out. The seed is shown as a
  numbered grid. The locked screen and the sent screen are laid out around one icon.
- A sent transaction's id can be copied.

### Fixed

- The Receive QR code did not redraw after picking another address.

## [v0.7.0] - 2026-11-30

### Added
- **Everything** on the Send tab sends all that is spendable to one address, from every
  subaddress, with the fee taken out of it, through the same review screen. The review
  names any money still waiting for confirmations, which stays in the wallet, and says
  when the wallet needs more than one transaction. In a terminal: `omanero send <address> all`.
- The Receive tab can ask for an amount: the QR code and **Copy link** (a `monero:` link)
  carry it, so a wallet that scans or opens them fills it in. In a terminal: `omanero qr --amount 0.05`.

## [v0.6.0] - 2026-11-30

### Added
- Subaddresses: **New address** on the Receive tab makes one, with an optional label, and
  the address picker above it copies or shows the QR code of any of them. Up to 50 per
  wallet, so a restore from the seed always finds payments to them. History says which
  subaddress a payment went to. On the command line: `omanero address` and
  `omanero address new [label]`; `omanero qr` takes one of the wallet's addresses.

## [v0.5.8] - 2026-11-20

### Fixed
- The wallet's text fields and the idle-lock number field stay read-only until they have
  keyboard focus, and closing the popup moves focus off them. Qt reads the clipboard on every
  clipboard change for each editable text field, visible or not, so a slow or oversized
  clipboard offer from another app could stall the shell while the popup was hidden.

### Changed
- The README states up front that the first load asks for your sudo password once to install
  `monero-wallet-rpc` and the other packages, and how to install them yourself.

## [v0.5.7] - 2026-11-19

### Changed
- The marketplace listing has a preview picture (the Send tab, `preview.png` at the root)
  and a fuller description of what the wallet does.

## [v0.5.6] - 2026-11-18

### Fixed
- The browser setup touches only what belongs to this plugin folder. The installer no
  longer overwrites a native messaging registration (`NativeMessagingHosts/io.github.sette7blo.omanero.json`)
  that points at another program, or one that is a symlink, and the uninstaller removes a
  registration only when it points at this folder's `bin/omanero`.
- The uninstaller removed the extension by the folder name of versions before 0.5
  (`extension`), not `extension/x`: it could leave the extension loaded, or cut another
  extension's path in the `--load-extension` list. It now removes exactly this folder's
  entries, from every flags file the installer writes to (it only looked at two), keeps
  every other entry, and drops a line left empty. The installer edits the list the same
  way, entry by entry.

## [v0.5.5] - 2026-11-18

### Fixed
- `uninstall.sh` locks the wallet with the plugin's own `bin/omanero`, never with
  whatever is at `~/.local/bin/omanero`.
- The `monero:` link handler is registered only when `omanero.desktop` is the plugin's
  own launcher link, also with `--take-links`. When that name belongs to another
  launcher, setup leaves the handler alone and says so, and `uninstall.sh` leaves a
  handler entry naming it in place.

## [v0.5.4] - 2026-11-18

### Fixed
- The launcher (`omanero.desktop`) runs the plugin's own `bin/omanero` instead of `~/.local/bin/omanero`,
  which may belong to another program when the installer left it alone. Launchers written by earlier versions are rewritten on the next load.
  If the plugin folder's path holds characters a launcher cannot carry safely, no
  launcher is made.

## [v0.5.3] - 2026-11-18

### Fixed
- The installer no longer moves an existing `~/.local/bin/omanero` or `omanero.desktop` aside
  to put its own link there. A path that is already taken is left as it is, and the
  plugin works without the link. The uninstaller removes only links that point into the
  plugin. Backups made by earlier versions (`*.bak.<date>`) are not touched.

## [v0.5.2] - 2026-11-18

### Fixed
- Unlocking is about twice as fast. `monero-wallet-rpc` made itself a new TLS
  certificate for every connection, 4 to 12 seconds each on some machines. Its local
  port no longer uses TLS (it only listens on 127.0.0.1), and the node connection gets a
  certificate made by `openssl` in milliseconds, new at each unlock so the node cannot
  link two sessions by it. Without `openssl` it works as before.
- After unlocking, the panel no longer shows the password field again for a few seconds
  before the wallet appears.

## [v0.5.1] - 2026-11-16

### Security
- Nothing is sent to the wallet port until the system confirms that the other end of
  the connection belongs to you, and until it has proven it holds the session login.
  Another user on the same machine could take the port in the instant before
  `monero-wallet-rpc` bound it and be sent the seed and password of a wallet being
  restored, or the password of one being created or unlocked. Reported in the
  marketplace review.
- Locking the wallet takes a newly created seed off the screen even when "I wrote it
  down" was never pressed, whether it is locked from the bar, the panel, a terminal or
  by the idle timer. `omanero seed` shows it again after unlocking.

## [v0.5.0] - 2026-11-16

### Added
- The browser extension works on GitHub too. On a repo's front page it reads the address
  the repo publishes in `manifest.json` (`funding.monero`) or as a `monero:` link in
  `.github/FUNDING.yml`, fetched once a day at most from the repo on screen, and finds
  addresses in READMEs and profile bios. The Tip control sits beside the Releases
  heading, also for a repo whose only address is in its README. The panel names the
  repo and says when it is a fork.

## [v0.4.0] - 2026-11-16

### Added
- The header names the open wallet when there is more than one, and so do the bar
  tooltip and the unlock field. On stagenet the balance line says `Stagenet`.
- A wallet button in the header, or `W`, lists the wallets to switch to.
- Keys: `1` to `4` pick a tab, `Tab` and `h`/`l` step through them, `Shift+L` locks.

## [v0.3.0] - 2026-11-16

### Added
- The Plugins tab is now **Authors** and also lists installed apps whose AppStream file
  carries `<custom><value key="Monero::address">...</value></custom>`. The README explains
  how app authors add it.

### Changed
- While a wallet is created, restored or unlocked, the form's fields are locked and the
  button shows the progress with moving dots, instead of a field that looks typeable.

## [v0.2.0] - 2026-11-15

### Added
- The browser extension lives in `extension/x/` so its `manifest.json` is not
  a second plugin manifest next to the Omarchy one.
- Installing is one command: `omarchy plugin add https://github.com/sette7blo/omanero.git --enable`.
  The first time the plugin loads it installs `monero-wallet-rpc`, `python3`,
  `qrencode`, and `wl-clipboard` if they are missing, then links the command,
  the `monero:` handler, and the X extension. A terminal opens only for the
  package password.
- Several wallets: add another under a name, switch between them, and remove one from
  omanero (its files are moved to `removed/`, never deleted). In Settings, and as
  `omanero wallets`, `create --name`, `restore --name`, `use` and `forget`.
- Plugins tab: tip the authors of installed Omarchy plugins whose `manifest.json` has
  `"funding": { "monero": "<address>" }`. Also `omanero plugins` in a terminal.

### Changed
- The plugin's own manifest names a Monero address for tips, and `LICENSE` names
  `sette7blo` as the copyright holder.

## [v0.1.0] - 2026-11-15

First release. Sending a payment end to end has not been tested yet: try stagenet or a
small amount first.

### Added
- Hot Monero wallet in the Omarchy bar that uses a remote node: no local node, no
  blockchain download.
- Create a wallet, or restore one from a 25-word seed and a restore height given as a
  block number or a date.
- Send with a review step that shows the real fee before anything is broadcast, receive
  with a copyable address, and a history of recent payments.
- Handler for `monero:` links: the panel opens with the address and amount filled in.
- Browser extension for X (`extension/`): a Tip control next to Monero addresses in bios
  and posts, the bar icon in the accent colour when the page in front has one, and
  "Tip @name" in the panel. People whose bio was seen with an address get an XMR badge
  next to their name in the feed and in follower lists.
- Settings for the node (Cake Wallet's three defaults or any other), mainnet or
  stagenet, and auto-lock after idle minutes.
- `omanero` command line tool and a launcher.
- Receive tab can show the address as a QR code (`omanero qr` in a terminal).

[Unreleased]: https://github.com/sette7blo/omanero/compare/v0.9.2...HEAD
[v0.9.2]: https://github.com/sette7blo/omanero/compare/v0.9.1...v0.9.2
[v0.9.1]: https://github.com/sette7blo/omanero/compare/v0.9.0...v0.9.1
[v0.9.0]: https://github.com/sette7blo/omanero/compare/v0.8.3...v0.9.0
[v0.8.3]: https://github.com/sette7blo/omanero/compare/v0.8.2...v0.8.3
[v0.8.2]: https://github.com/sette7blo/omanero/compare/v0.8.1...v0.8.2
[v0.8.1]: https://github.com/sette7blo/omanero/compare/v0.8.0...v0.8.1
[v0.8.0]: https://github.com/sette7blo/omanero/compare/v0.7.0...v0.8.0
[v0.7.0]: https://github.com/sette7blo/omanero/compare/v0.6.0...v0.7.0
[v0.6.0]: https://github.com/sette7blo/omanero/compare/v0.5.8...v0.6.0
[v0.5.8]: https://github.com/sette7blo/omanero/compare/v0.5.7...v0.5.8
[v0.5.7]: https://github.com/sette7blo/omanero/compare/v0.5.6...v0.5.7
[v0.5.6]: https://github.com/sette7blo/omanero/compare/v0.5.5...v0.5.6
[v0.5.5]: https://github.com/sette7blo/omanero/compare/v0.5.4...v0.5.5
[v0.5.4]: https://github.com/sette7blo/omanero/compare/v0.5.3...v0.5.4
[v0.5.3]: https://github.com/sette7blo/omanero/compare/v0.5.2...v0.5.3
[v0.5.2]: https://github.com/sette7blo/omanero/compare/v0.5.1...v0.5.2
[v0.5.1]: https://github.com/sette7blo/omanero/compare/v0.5.0...v0.5.1
[v0.5.0]: https://github.com/sette7blo/omanero/compare/v0.4.0...v0.5.0
[v0.4.0]: https://github.com/sette7blo/omanero/compare/v0.3.0...v0.4.0
[v0.3.0]: https://github.com/sette7blo/omanero/compare/v0.2.0...v0.3.0
[v0.2.0]: https://github.com/sette7blo/omanero/compare/v0.1.0...v0.2.0
[v0.1.0]: https://github.com/sette7blo/omanero/releases/tag/v0.1.0
