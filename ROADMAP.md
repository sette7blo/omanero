# Roadmap

## Where we are

v0.9.2 released 2026-12-05 (marketplace review: the lock grace needs recent wallet progress
also while the wallet service is silent). v0.9.1 the same day (restore lock grace from
built-in block times). v0.9.0 the same
day (marketplace review): idle auto-lock on the wallet's own progress,
no package installs on load, browser extension off until turned on. v0.8.2/v0.8.3 the same
day: restore heights from built-in block times instead of the node. v0.8.0 released 2026-12-01 (v0.8.1 the same day: new screenshots): the panel redesigned around a home screen, with pages for
Send, Receive, History and Tip authors and checks while typing. v0.7.0 (2026-11-30) added
send everything and an amount on the Receive QR code; v0.6.0 the same day subaddresses. Listed on the Omarchy
marketplace since 2026-11-19; later versions go through a verify request there.
The update to v0.9.2 (verify request omacom/omarchy-plugin-marketplace#15396) passed
the code review on 2026-12-05. It waits for the listing to switch to manual setup,
because the Monero package is installed separately; that override is marketplace PR #17086.
Checked on stagenet against a real `monero-wallet-rpc` 0.18.5.4 on 2026-11-15: create,
sync, lock, unlock, wrong password, restore by date, address checks, review with no funds,
history, link request, seed. A real send and the Authors tab were confirmed by hand by
2026-11-30, and subaddresses on screen on 2026-11-30.

Tipping on X is omanero's own browser extension (`extension/`), decided 2026-11-15:
XMRadar was dropped as too heavy and as a separate thing that cannot light the bar icon.
Checked end to end in a headless Brave 157 against a fake X page (`tests/e2e/run.sh`),
and by hand on real X the same day: Tip controls, name badges, the lit bar icon and
"Tip @name" in the panel all showed. `install.sh` loads it through the browser flags file.

GitHub (2026-11-16, v0.5.0): the same extension reads a repo's `manifest.json`,
`.github/FUNDING.yml` and README, and a profile's bio. The Tip control sits beside the
Releases heading. Checked in headless Brave (`MODE=github tests/e2e/run.sh`) and seen on
a real repo page the same day.

xmr.bio's signed directory was looked at on 2026-11-15 and left out: 110 entries, one
small operator, and it would be the extension's first network request.

Tipping plugin authors (2026-11-15): the convention is `"funding": { "monero": "..." }`
in a plugin's `manifest.json`, documented in the README. The Authors tab reads installed
manifests. The author's own plugins carry the field since 2026-11-15.

Several wallets (2026-11-15): add, switch and remove in Settings and on the command line.
Tested against the fake wallet service only; not yet seen on screen or with the real one.

Apps (2026-11-16): `Monero::address` in an app's AppStream `<custom>` block, read from
the installed metainfo files and listed in the Authors tab. Proposed to flea and
RAWmakase; nobody ships it yet.

## Next, in order

1. Look at the several-wallets views on screen: add, switch and remove in Settings.
2. Confirm each of the three default mainnet nodes syncs a wallet.
3. Propose a Tip button to the two plugin managers (omaplug and juancasanueva's
   plugin-manager): read `funding.monero` from the manifest, open a `monero:` link.

## Ideas, not scheduled

- Polyseed (16-word) restore.
- Fiat value next to amounts.
- Tor or a SOCKS proxy for the node connection.
- Verified addresses and badges for people never visited: check handles against
  xmr.bio's signed directory. It would be the extension's first network request, so it
  needs an explicit decision.
- Check the address checksum in the extension, so a mistyped address gets no Tip control.
- Firefox build of the extension.
- Translations: move the panel strings into `i18n/en.json`.

## Standing constraints

- Hot wallet for small amounts. No feature that encourages keeping savings in it.
- Nothing is ever sent without the review screen and an explicit press. A `monero:` link
  only fills in the form.
- Seeds, passwords and the wallet service login never appear on a command line, in a
  log, or in the bar config. The seed is never copied to the clipboard.
- No balance on the bar.
- Uninstalling never deletes wallet files, and removing a wallet only moves them aside.
- No local node. The plugin stays light.
- The browser extension reads x.com and github.com and talks to the wallet tool. Its
  only network requests are a repo's `manifest.json` and `FUNDING.yml`, from the repo
  on screen, without cookies. No other requests, no keys, no wallet logic in the browser.
- Text from a link, a web page or the wallet service is untrusted: plain text in the UI,
  separate arguments in commands.
