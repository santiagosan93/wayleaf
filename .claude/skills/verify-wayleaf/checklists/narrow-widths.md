# Narrow widths checklist

Run this for any page or component that changes layout. Widths under 500 px need Chrome device emulation (`Emulation.setDeviceMetricsOverride`), because a headless window cannot be narrower than 500 px. `scripts/reading_group_layout.rb` does it for the reading group pages.

## Check at 375, 768, 1024 and 1280 px

- **No horizontal scroll.** `document.documentElement.scrollWidth` is at most `clientWidth`, on every page the change touches, signed in and not.
- **Every control reachable.** Buttons and links stay inside the window, including Edit and Remove next to a long title.
- **Nothing clipped or overlapping.** Take a screenshot at each width and look at it.

## Check with awkward content

- **Long names.** A 60-character name with no spaces in a group name, book title and author. It wraps or truncates and pushes nothing off screen.
- **Empty states.** An empty library, a book with no groups, a group with no ticked sections. The page still reads well and offers the next step.
- **Many items.** A book with 40 or more chapters stays scrollable and keeps its layout.

## Pass

- Every width and every awkward case passes. Record `scrollWidth` and `clientWidth` per page and width in the evidence folder.
- A tick or save keeps `scrollY` within 2 px at each width.

## Gotchas

- Rebuild Tailwind (`bin/rails tailwindcss:build`) after adding classes to a running instance.
- Use `min-w-0` on flex and grid children, and `break-words` on user text, before blaming the width.
