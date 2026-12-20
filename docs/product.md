# Wayleaf

A grown-up reads a book aloud. For each chapter, Wayleaf gives short activities and pictures matched to the listeners' age band, so the kids stay immersed in the story. Wayleaf never rewrites the book.

## Decisions

- **Book sources:** Project Gutenberg import and EPUB upload. Uploaded books stay private to the account.
- **Age:** fixed bands, one band per reading group, no mixing. Each band has its own art style and its own set of character designs.
- **Audience:** parents reading at home come first. Teachers and classrooms come later.
- **Reader:** a grown-up reads aloud and the kids listen.
- **Per chapter pack** (quick, no long activities):
  - 3–5 images in total: scene visuals and character introductions. Several characters can share one image, for example the dwarves arriving together.
  - Listen-for cues, like "clap when Gandalf speaks".
  - One coloring page.
  - One "what happens next?" question at the end.
- **Character consistency:** simple faces. Kids recognise a character by signature clothing colours, a prop and a silhouette, all recorded in that character's design card. Each character gets a character sheet, which every later image uses as a reference.
- **Coloring pages:** the character's name is printed underneath each character, and nothing else.
- **Delivery:** a web page per chapter, with a printable PDF pack.
- **Spoilers:** content is shown only up to the chapter the group is on.
- **AI models:** direct API accounts with each company, with no middleman such as OpenRouter. The app has one `Ai::Client` with a small adapter per company. Each task names its model in config as `provider:model`, so swapping to a model whose company already has an adapter means changing one setting. Start with Anthropic (text) and Google (images). Add OpenAI or FLUX adapters only if we want to compare against them.

## Later

- **PDF upload:** extract the text first, then map the chapters on that text.
- **LoRA per character:** train a small custom model for each main character, for stronger consistency than reference images give. Only if reference images aren't good enough.
- **Mixed-age groups:** several bands in one group, with readers side by side.
- **Teachers and classrooms.**
