# Changelog

All notable changes to Lectern. Versions follow [Semantic Versioning](https://semver.org); the build number (`CFBundleVersion`) goes up by one with every release.

## Unreleased

### Added
- Presentation mode for slides: View ▸ Start Presentation (⌥⌘P) shows the document one page at a time over a whole display, on black, from the page you're reading. The arrow keys, Space, Page Up and Page Down and presentation remotes move between slides; type a slide number and press Return to go to it; B or W blanks the screen; Escape ends. When it ends, Lectern shows the last slide you presented, and Back returns to where you were reading. With a second display, the slides go there and the Lectern window stays on yours. The first time you open a slide deck, a notice mentions the command.
- Previewing a citation in a paper shows the cited work instead of the reference list's page: its title, authors, URL, series and year, read from the paper's own reference list. This works whether you hover, Force Click or use the keyboard. Keywords and abstract are listed too, but say "Not in the reference": reference lists don't print them, and Lectern doesn't look papers up online. Go and Open in Split still take you to the entry. Figure, section and other links still preview their page.

### Fixed
- Copy (⌘C) works while a link preview is open. A preview, including one that opens when the pointer rests on a link, took the keyboard focus, so Copy did nothing even with text selected on the page. Text you select inside a preview is still what gets copied.

## 1.0.2 (build 3), 2026-11-02

### Fixed
- A new split opens at half the window. In a wide window it had opened as a narrow strip, too small to read, because macOS 26 counts the divider between the panes as one of them.

## 1.0.1 (build 2), 2026-11-02

Two fixes, and support for macOS 27: the automated tests pass there, but it hasn't been checked by hand yet. The minimum is still macOS 26 on Apple Silicon.

### Fixed
- A double-clicked link is followed once, not twice: a web link no longer opens twice, and a blocked link is explained once.
- Searching a long document for a common word is faster. Lectern now marks only the matches it can highlight, the first 5,000 (as many as the results list shows), instead of every match. In a 1,500-page document with 45,000 matches, marking them all had made the search take more than twice as long.

### macOS 27
- Lectern now ignores the whole click on a form field, not just the moment the button goes down. Nothing changes in use: forms were already read-only on macOS 27 in 1.0.0. This guards against macOS 27's PDF engine, which acts later in a click than macOS 26 does.

### Installing and updating
- A one-line Terminal installer that skips the Open Anyway step, and the Homebrew tap `ronimoe/lectern`; see [docs/INSTALL.md](docs/INSTALL.md).
- This is the first update. If you ticked "Remember in Keychain" for a document, macOS may ask once whether the new version may read that password; if you decline, Lectern asks for the document's password instead.
- Update checks are off unless you turned them on, so choose Lectern ▸ Check for Updates…. With Homebrew, run `brew upgrade --cask lectern`.

## 1.0.0 (build 1), 2026-10-31

The first release: a calm, native PDF reader for macOS 26 on Apple Silicon. No accounts, no telemetry, no ads, no AI, and it works offline.

### Reading
- Native windows and tabs, recent files, and an empty state that offers only Open and your recent documents.
- Single or two-up pages, continuous or paged scrolling, cover-page and right-to-left spreads from the document's own hints, fit page, fit width and zoom that survive resizing.
- View-only rotation that is never saved into the file.
- Password-protected documents, with an opt-in "Remember in Keychain" and respect for the document's permissions.
- Printing, and distraction-free mode (⇧⌘F).
- The Lectern app icon, a folded white "L" on red, in every macOS 26 appearance (light, dark, tinted and clear). The logo isn't covered by the GPL, so forks use their own (`design/logo/LICENSE.md`).

### Navigation
- A sidebar with thumbnails, the table of contents, reader bookmarks, annotations and search results.
- Go to Page using the document's own page labels.
- Back and forward history per pane that records jumps, not scrolling.
- Your place is kept across zoom, resize, layout and rotation changes, file reloads and relaunches, per document.
- Progressive search with Match Case and Whole Word, excerpts, and a clear message for scanned pages without text.

### Never losing your place
- Link previews on hover, Force Click or from the keyboard, with Go, Open in Split and Dismiss.
- A split view of the same document, each pane with its own place, zoom and history.
- Web links open only when clicked; launching apps, opening other files, form submission and scripts are blocked with an explanation.

### Annotations
- Highlight, underline, strike-through, sticky notes and comments in six named colours, with undo and redo, an annotation list, and Next/Previous Annotation.
- Saving appends to the PDF without rewriting it, checks the written file before it replaces the original, and never uses PDFKit's own save. Signed, certified and Reader-extended files are saved as a copy.
- Annotations can be saved into password-protected PDFs (RC4, AES-128 and AES-256), which stay encrypted with their own key and password. A file whose permissions forbid commenting can be annotated once its owner password is entered. Certificate-encrypted files, Acrobat 9's AES-256 (revision 5) and custom encryption filters are explained and not changed.
- Unsaved annotations are journaled and offered back after a crash. An encrypted document's journal is itself encrypted, and is offered back only once the document is unlocked.
- When a file changes on disk, a clean document reloads silently; one with unsaved annotations asks whether to reload or save a copy.
- Forms are shown read-only and never changed.

### Your data
- Reading positions, history, bookmarks and view settings stay on this Mac. Bookmarks export as JSON.
- Optional session restore, following the macOS setting by default.
- Optional update checks (Sparkle 2, EdDSA-signed), off unless you turn them on.

### Release
- Ad-hoc signed DMG that opens to a "drag Lectern to Applications" window, and a Homebrew cask in the project's own tap; see [docs/INSTALL.md](docs/INSTALL.md).
- The GPL-3.0 licence and third-party notices are in the app (Help ▸ Licence, Help ▸ Acknowledgements) and on the disk image. The About panel shows the version, copyright, source repository and the no-telemetry promise.
- Help ▸ Known Limitations lists what 1.0 doesn't do; see [docs/known-limitations.md](docs/known-limitations.md).
- Performance measured on representative documents (a 475-page book, a 3,270-page manual, a 200-page image report and a scan); see [docs/performance.md](docs/performance.md).
