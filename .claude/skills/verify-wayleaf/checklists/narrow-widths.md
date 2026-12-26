# Narrow widths checklist

Run this for any page or component that changes layout. Widths under 500 px need Chrome device emulation (`Emulation.setDeviceMetricsOverride`), because a headless window cannot be narrower than 500 px. `scripts/reading_group_layout.rb` does it for the reading group pages.

Run `scripts/text_widths.sh <evidence-subdir> <label> [path ...]` for every page the change touches. With no paths it sets up the awkward content below and checks the library, add-book, both book pages, new group, the long group and its edit page. It also creates and removes a group and a book with 60-character names and measures each page while its flash shows. It measures every item in this list, clipped text included, except screenshots and scroll position, at all four widths, and prints `TEXT-WIDTHS PASS` or the failing elements. It then measures the same pages on touch screens (375 and 430 px portrait, 844 px landscape), where every text field must be at least 16px or iPhone Safari zooms in when it is tapped. A page that passes `scrollWidth` alone can still squeeze its title to 0 px, so the width of each heading and each piece of text counts as much as the page width.

## Check at 375, 768, 1024 and 1280 px

- **No horizontal scroll.** `document.documentElement.scrollWidth` is at most `clientWidth`, on every page the change touches, signed in and not.
- **Headings get real width.** Read each `h1` and `h2`'s rendered width and height (`getBoundingClientRect`). Fail if any heading is narrower than about 120 px or taller than about 6 lines (60 wide letters such as `W` take 5 lines at full width; a squeezed heading takes dozens). A `shrink-0` sibling next to a `min-w-0 flex-1` column (a cover, "+ New reading group", Edit and Remove) can take every pixel, leaving the title one letter per line.
- **No squeezed text.** Fail if any text element is narrower than about 120 px and its text wraps onto a second line. A short label that fits on one line (a pill, "Sign out") is fine.
- **Every control reachable.** Buttons and links stay inside the window, including Edit and Remove next to a long title.
- **Nothing clipped or overlapping.** Fail if any piece of text has a line outside the box of its nearest `overflow-hidden` (or `clip`) ancestor, unless that box ends the text with an ellipsis (`line-clamp-*`, `truncate`). Compare each text line's rect (`Range#getClientRects`) with the box's `getBoundingClientRect`, and record the box's `scrollHeight` against its `clientHeight`. A placeholder cover is such a box: centred text taller than the cover loses its first and last lines with no sign it was cut, and two of three screenshot checkers missed it. Then take a screenshot at each width and look at it for overlap.

## Check with awkward content

- **Long names and many chapters together.** A book with a 60-character title with no spaces, a 60-character author and 45 chapters, plus a 60-character group under it. Make it with `ruby scripts/make_epub.rb tmp/books/long-title-45.epub <title> <author> 45`, or let `LibrarySetup.long_book_shelf` build and upload it. Each name wraps or truncates and pushes nothing off screen, and the book page's remove button stays inside the window.
- **Flash messages with long names.** Every notice and alert that carries a name, with a 60-character name of wide letters (`W`): creating a group, removing a group, removing a book, and the gone notices for a removed group and book. Measure the page each one lands on while the flash shows. `text_widths.sh` with no paths does this at every width.
- **Empty states.** An empty library, a book with no groups, a group with no ticked sections. The page still reads well and offers the next step.
- **Many items.** The 45-chapter group page stays scrollable and keeps its layout, and each chapter title gets real width next to its "Make pack" button.

## Pass

- Every width and every awkward case passes. Record `scrollWidth`, `clientWidth` and each heading's width and height per page and width in the evidence folder (`text_widths.sh` writes them).
- A tick or save keeps `scrollY` within 2 px at each width.

## Gotchas

- Rebuild Tailwind (`bin/rails tailwindcss:build`) after adding classes to a running instance.
- Use `min-w-0` on flex and grid children, and `break-words` on user text, before blaming the width.
