# Previewing and downloading a pack

A ready chapter has a "Preview" link. The preview shows the pack's pictures, each with a "Leave this out" switch, offers "Try again" on a refused one, and downloads the PDF on the grown-up's paper size.

## Sub-features

- `preview` `GET /reading_groups/:id/chapters/:chapter_id/pack`. A pack that isn't ready for the group's sections sends the grown-up back to the chapter list with a notice.
- `leave-out` `PATCH /reading_groups/:id/pictures/:picture_id` with `on=true|false` adds or removes one row in `left_out_pictures`. It belongs to the group, never to the shared pack. The guide drops any activity that names or points at a picture that isn't in the PDF, and the card says which. Without JavaScript, "Save choices" sends `PATCH .../pack/left_out_pictures`.
- `download` `GET .../pack/pdf`. A click while a switch is still saving waits for the save. A failed save means no download and a message.
- `try-again` `POST /reading_groups/:id/pictures/:picture_id/retry` claims the picture (`retry_token`), queues `RetryPictureJob` once, and the card turns into the picture over Turbo Streams. The picture stays `refused` until it is drawn, so no group loses its ready pack. A claim older than 15 minutes can be taken again. When the account is out of service the card says why: "The image model has run out of credit. Please contact Santi to top it up." for `Ai::OutOfCredit`, otherwise "We can't draw pictures right now. The problem is on our side, so please try again later.", each followed by "The rest of the pack still works.".
- `paper-size` `GET/PATCH /settings`.

## Driving it

- `scripts/pack_preview.sh pack-preview` needs the instance launched with `WAYLEAF_FAKE_AI=true` (`bin/verify-all` does). It prints `PACK-PREVIEW PASS`, keeps each downloaded PDF, and runs `text_widths.sh` on the preview, settings and group pages. It sets a picture to `refused` with SQL, because the fake adapter never refuses.
- Real APIs: launch without `WAYLEAF_FAKE_AI`, load a finished pack, and drive the page. A retry costs one picture, about US$0.10.
- Read a downloaded PDF with `pdftoppm -r 70 -png file.pdf page` and again with `-gray`, and look at every page.
