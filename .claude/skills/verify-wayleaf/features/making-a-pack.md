# Making a pack

A grown-up clicks "Make pack" on a chapter of a group's page, sees a spinner, and the row turns into "★ Ready" by itself over Turbo Streams. A second group of the same age range on the same book sees the chapter ready at once.

## Sub-features

- `make-pack` `POST /reading_groups/:id/chapters/:chapter_id/pack` claims the chapter's pack (one per chapter and age range), adds the group's chosen sections to the pack's `requested_sections`, starts `MakePackJob` unless one is already working on the pack, and redirects to the group page, whose row now shows "Making your pack…". The running job makes every requested section, so a second group of the same age range that clicks while the pack is being made gets its sections from the same job. A click on a chapter that is already ready for the group does nothing. A chapter at or after one whose analysis was refused shows "This chapter can't be made." and makes nothing.
- `ready-row` the pack job broadcasts the replaced row to every group of the same book and age range, so an open page turns to "★ Ready" with no reload. The job runs in the jobs process, so the broadcast reaches the server through Solid Cable, and `config.action_cable.allowed_request_origins` in `development.rb` lets `127.0.0.1`.
- `reuse` a group of the same age range opens the chapter ready and no row is added to `chapter_packs`, `pictures`, `pack_sections` or `sheets`.

## Driving it

- `scripts/making_a_pack.sh making-a-pack` walks it at 375 px and 1280 px with `WAYLEAF_FAKE_AI=true`, which swaps both providers for `Ai::FakeAdapter` (canned replies, one second a call, a one-pixel PNG). `bin/verify-all` sets that variable and runs the script. It prints `MAKING-A-PACK PASS` and writes screenshots and `results.txt` to `tmp/verify-evidence/making-a-pack/`.
- Real APIs: launch without `WAYLEAF_FAKE_AI`, add *Peter Pan*, and run `AI_RUN_OUT=<dir> AI_RUN_CAP=<usd> scripts/pack_run.sh`. It costs money (see `ai-sheets.md` for the keys). It guards the spend, makes the pack twice (cold, then with the sheets kept), opens a second group, and writes `calls.jsonl`, `summary.json` and the pictures.
