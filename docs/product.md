# Wayleaf

A grown-up reads a book aloud. For each chapter, Wayleaf gives short activities and pictures matched to the listeners' age band, so the kids stay immersed in the story. Wayleaf never rewrites the book.

## Decisions

- **Book sources:** Project Gutenberg import and EPUB upload. Uploaded books stay private to the account.
- **Age:** four fixed bands, one band per reading group, no mixing. Each band has its own art style and its own set of character designs.
  - **4 to 5:** pre-readers. Picture-book age, before school-age reading.
  - **6 to 7:** beginning readers. Early-reader books, first years of school.
  - **8 to 10:** independent readers. Chapter books, moving into middle grade.
  - **11 to 13:** middle grade. Longer novels, and the age when more abstract thinking starts.
- **Audience:** parents reading at home come first. Teachers and classrooms come later.
- **Reader:** a grown-up reads aloud and the kids listen.
- **Per chapter pack** (quick, no long activities):
  - 3–5 images in total: scene visuals and character introductions. Several characters can share one image, for example the dwarves arriving together.
  - Listen-for cues, like "clap when Gandalf speaks".
  - One coloring page, for the 4 to 5 and 6 to 7 bands only. The 8 to 10 and 11 to 13 bands get none, which also saves one image per chapter. Their replacement activity is still open.
  - One "what happens next?" question at the end.
- **Character consistency:** simple faces. Kids recognise a character by signature clothing colours, a prop and a silhouette, all recorded in that character's design card. Each character gets a character sheet, which every later image uses as a reference.
- **Place and object consistency:** places and objects that come back across chapters get a design card and a reference sheet too, the same way characters do. For example, Dorothy's farmhouse or the Yellow Brick Road. Every image that shows one uses its sheet as a reference, so it looks the same from chapter to chapter.
- **Coloring pages:** the character's name is printed underneath each character, and nothing else.
- **Delivery:** a web page per chapter, with a printable PDF pack.
- **Spoilers:** content is shown only up to the chapter the group is on.
- **AI models:** direct API accounts with each company, with no middleman such as OpenRouter. The app has one `Ai::Client` with a small adapter per company. Each task names its model in config as `provider:model`, so swapping to a model whose company already has an adapter means changing one setting. Start with Anthropic (text) and Google (images). Add OpenAI or FLUX adapters only if we want to compare against them.

## Later

- **PDF upload:** extract the text first, then map the chapters on that text.
- **LoRA per character:** train a small custom model for each main character, for stronger consistency than reference images give. Only if reference images aren't good enough.
- **Mixed-age groups:** several bands in one group, with readers side by side.
- **Teachers and classrooms.**

## Image trial results (2026-12-20)

We tested whether image models keep characters recognisable. Claude Opus 5.5 read chapters 1 to 3 of *The Wonderful Wizard of Oz* and wrote 9 design cards and 15 scenes. Google's image models then drew 27 images per run. Runs: Nano Banana 2 (`gemini-3.1-flash-image`) for ages 5 to 7 and 11 to 13, and Nano Banana Pro (`gemini-3-pro-image`) for ages 5 to 7.

- **Character consistency holds.** Each character sheet was passed as a reference image to every scene. Characters kept their signature colours and props in all 15 scenes of every run.
- **Model choice:** Nano Banana 2. Pro made the same kinds of mistakes in this test, plus its own, and costs more. A median image took 11 seconds.
- **Places and objects need reference sheets too.** The farmhouse had no sheet and changed colour between chapters.
- **Coloring pages lose colour cues.** In line art, Toto (black fur) was drawn as a white dog twice. The name under each character keeps them identifiable. Design cards should give each character a shape cue that works without colour.
- **Text:** names under characters rendered correctly every time. Prompts must forbid any other text, because models added sound words like "WOOF!".
- **Age styles** were clearly distinct between the two bands.
- The image API returns JPEG data.

### Second trial: *Peter Pan* (2026-12-20)

Same setup with the new rules: place sheets, no coloring for 11 to 13, no stray text. Chapters 1 to 3, Nano Banana 2, ages 4 to 5 and 11 to 13.

- **Place sheets fixed the drift.** The nursery (cuckoo clock, pink curtains, fireplace, three beds, Nana's kennel) and the street (terraced houses, red door, lamp posts) looked the same in every scene, in both bands.
- **The image model refuses some famous character names.** Gemini blocked images whose prompt named "Peter Pan", even though the book is public domain, including scenes Peter is not in, because the book title was in every prompt. Fix, tested: when an image is refused, retry once with the title and every character name swapped for neutral labels ("character 1"), keeping the design cards and reference sheets. That unblocked Peter's sheet in both bands and the scenes around him, and his scenes then matched his sheet. Coloring pages are the exception, because the model prints the names. There the names should be added by us after drawing, not by the model.
- **A refused sheet breaks consistency silently.** Scenes still render without the missing reference. If the nameless retry also fails for a main character, stop and report instead of drawing that character freehand.
- **Some refusals are about the action, not the name.** "Nana springs at Peter" (a dog lunging at a child while the mother screams) stayed blocked without names. A second fallback could ask Claude to re-describe the moment more gently.
- **Not everything is a place.** The analysis treated Peter's shadow as a place. Objects need their own category, or the analysis prompt should say what counts as a place.
- **Stray text dropped but didn't vanish.** "PETER" appeared on a thought bubble map and "NANA'S" on a dog bowl. Coloring pages printed only names, but one labelled the same character twice and drew Peter with Tinker Bell's wings.
