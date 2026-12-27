# Wayleaf

A grown-up reads a book aloud. For each chapter, Wayleaf gives short activities and pictures matched to the listeners' age range, so the kids stay immersed in the story. Wayleaf never rewrites the book.

In the field's terms, Wayleaf supports **interactive read-alouds** of real chapter books at home. The grown-up reads the unchanged text aloud. For each chapter, Wayleaf generates a printable pack matched to the group's **listening level** (what kids understand by ear, which runs ahead of what they can read alone):

- **On-model** pictures of the characters and places, kept consistent by **model sheets**, location sheets and a **height lineup** used as references.
- **Total physical response** listen-for cues: kids answer cue words with a sound or a body action, for points, as a winner or as a team.
- A **picture walk** before reading: the grown-up shows one or two pictures from the opening of the chapter and the kids guess what is going on. Never pictures from later in the chapter.
- One **DR-TA** pause (Directed Reading-Thinking Activity): at a marked spot the grown-up stops and asks what will happen next, the kids predict out loud, and the reading carries on so they find out whether they were right.
- **CROWD**-style talk prompts after reading, leaning on open-ended and distancing prompts (linking the story to the kids' own lives), never quiz-style recall.
- **Story props** to cut out, and a reading passport with badges.

Rewards celebrate taking part, stay low-stakes to avoid the **overjustification effect**, and never pay for the reading itself. Nothing in a pack shows or hints at anything past the current chapter.

## Decisions

- **Book sources:** every book arrives as an upload, an EPUB or a PDF. Wayleaf never searches or downloads from Project Gutenberg itself, because Gutenberg's site is for people, not programs, and it blocks servers that use it automatically. Gutenberg books still come in through the same upload:
  - A grown-up searches Wayleaf. Search only finds books in the catalog that some grown-up has already added.
  - When search finds nothing, Wayleaf links to Gutenberg's own search for the same words. The grown-up downloads the book's EPUB there and uploads it.
  - An EPUB that names itself as a Gutenberg book, with an identifier such as `http://www.gutenberg.org/16`, joins the catalog and is shared with every family. If that book is already in the catalog, the grown-up gets the stored one.
  - Any other upload stays private to the account, unless the owner makes it public.
  - The owner, the one person who runs this Wayleaf, can tick "Make this book public" when uploading. The book then joins the catalog and is shared like a Gutenberg book, once its chapters are approved. Nobody else is offered the box, and the server ignores it from anyone else.

  Uploads must be DRM-free. EPUBs bought from Kindle, Apple Books or Kobo are usually locked with DRM, which Wayleaf can't read, so a locked file is refused with a clear message saying why and where DRM-free books can be found, such as Standard Ebooks and Project Gutenberg.
- **Trusting the first Gutenberg upload:** the catalog keeps the first uploaded copy of each Gutenberg book. Someone could edit the text before uploading it, and every family adding that book afterwards would get the edited copy. This is accepted for the first version. If it ever matters, a "report a problem with this book" button is the fix.
- **Copyrighted books:** uploaded books, modern ones included, get the full illustrated pack. Every pack carries a "for family use only" notice, and packs are never shared between accounts or published, except for a book the owner has made public. Image models refuse some famous names, so the nameless retry stays in place. Revisit this with legal advice before a public launch.
- **Finding chapters in a PDF:** PDFs have no chapter markup, so Wayleaf tries these in order and uses the first that works:
  1. The PDF's own bookmarks (its outline), when it has them.
  2. The table of contents: chapter titles and page numbers, matched to the pages.
  3. Headings in the text, such as "Chapter 1" or "CHAPTER IV".
  4. Claude reading the text and marking where each chapter starts.

  The grown-up then sees the proposed chapters (title and opening line of each) and can fix them before any images are made. Scanned PDFs with no text layer are out of scope for the first version. Not tested yet: once we have a real PDF, an arena run compares the four methods on it and we keep the order that works best.
- **Age:** four fixed age ranges, one per reading group, no mixing. Each age range has its own art style and its own set of character designs.
  - **4 to 5:** pre-readers. Picture-book age, before school-age reading.
  - **6 to 7:** beginning readers. Early-reader books, first years of school.
  - **8 to 10:** independent readers. Chapter books, moving into middle grade.
  - **11 to 13:** middle grade. Longer novels, and the age when more abstract thinking starts.
- **Accounts:** one account per grown-up. There are no family accounts and no shared logins to design for.
- **Library:** each grown-up has a library of books. They can read as many of them at once as they like. A book is stored once in Wayleaf, and each grown-up who adds it gets their own grown-up book for it. Removing a book from the library removes that grown-up book and its reading groups. One rule then decides what happens to the book: **a book exists as long as a grown-up book points to it, unless it is in the catalog.** The catalog is the set of Gutenberg books and public books, shared by every family, so they always stay, with their reference sheets and packs, and nothing has to be generated again. Other uploads are never in the catalog, so removing the last grown-up book for one also removes the book, its reference sheets and its packs. They are never matched across accounts, even when two families upload the same file. This is the usual pattern of a shared catalog plus a personal library, with books cleaned up once nothing points to them.
- **Book covers:** the library shows each book's cover. Wayleaf uses the cover inside the EPUB or PDF, when there is one. Generating a cover is the last resort, only when the book has no cover image of its own. A generated cover is made once per book in one neutral style for every age range, and shared across families for Gutenberg books. If generating fails too, it shows a Wayleaf placeholder image.
- **Reading groups:** a reading group belongs to one book in the library. Its age range and score mode can be changed at any time, and later packs follow the new settings. A book can have as many reading groups as the grown-up likes, read in parallel, and each group has exactly one age range. Two groups of the same age range on the same book are allowed, so every group has a name the grown-up picks, for example "Bedtime with Mia" and "Saturdays with Leo".
- **Choosing a chapter:** the grown-up picks the chapter they want a pack for. Wayleaf does not track reading progress on its own. The chapter list shows each chapter's number and its title, such as "Chapter 3: Come Away, Come Away!", not just "Chapter 3".
- **Making packs:** a pack is made on demand, when the grown-up asks for that chapter. Nothing is made ahead of time in the background. A short wait is accepted, and in return no money is spent on packs nobody prints. While it is being made, the grown-up sees a simple spinner saying Wayleaf is working on it, with no progress bar or step-by-step updates. To keep AI spending under control, nobody can start packs for a whole book at once. For each book and age range, only two chapters that still need a pack are open: any being made come first, then the earliest in book order. That is chapters 1 and 2 at first, and each pack that is made opens the next one. The other chapters show as locked. A pack stopped by an outage, a refusal or a failure opens nothing, because its chapter still needs a pack. What counts is what the group sees: a chapter whose pack is ready for the group's own sections doesn't use up one of the two, even when a section only another group asked for is missing. So there is always a chapter to make or one being made, until every chapter that can be made is ready. If the grown-up then ticks a section those ready packs lack, their chapters need a pack again and take their places back. A later chapter nobody started locks again, one being made keeps its place until it is done, and one that was made stays open for good. Making more activity sections for a pack that was made before is always allowed. The limit is per book and age range, so a grown-up can still start two chapters in each of several age ranges or books. There is no account-wide limit yet.
- **Nothing is made twice:** everything Wayleaf generates is stored and reused, never paid for again. That includes reference sheets, pictures, activities and reading guides. Two groups with the same age range on the same chapter get the same pack. Gutenberg books are shared across all accounts, so the second family to ask for a chapter gets it without waiting. Uploaded books stay private to their account, unless the owner makes them public, and then they are shared the way Gutenberg books are. A pack that has been made costs nothing to open, so it is there for every grown-up who has the book, whoever made it, however far into the book it is.
- **Reference sheets:** a character's or place's sheet is made the first time a pack needs it, then reused by every later pack. No sheet is made for a character or place that hasn't appeared yet, in line with the spoiler rule.
- **Score mode:** each reading group plays either everyone for themselves or as a team. The mode changes only the reading guide, which explains how to score in that mode. Every other page of the pack is the same in both modes. The reading guide also covers only the activity sections chosen for the pack, so it never mentions cues or scoring that aren't there.
- **Leaving pictures out:** before downloading, the grown-up sees the pack's pictures, each with a "leave this out" switch, and the PDF is built from that choice. This is where pictures flagged as scary, and any that came out wrong, get dropped. There is no "redraw this picture" button in the first version.
- **Choosing activities:** the grown-up picks which activity sections go into a pack on the chapter screen, before clicking "make pack". The sections are the six in the activity table: Before reading, During reading (scored), After reading, Thinking and talking, Making, and Play. Each section is all or nothing, and Wayleaf chooses the activities inside it for that chapter. Each reading group remembers its last choice, so it is usually one click. If picking up front feels wrong in use, move the choice to after the first pack is made.
- **Paper size:** the grown-up chooses A4 or Letter once in their settings, defaulting from their country. Every PDF is laid out for that size.
- **Language:** English books only, with packs in English, for the first version.
- **Downloading again:** a pack, once made, can be downloaded again at any time from the chapter list. Its section and picture choices can be changed before downloading, at no cost, because everything is stored.
- **Pictures that can't be made:** if a picture is refused even after the nameless retry, the pack is still finished without it. The preview shows a placeholder saying it couldn't be drawn, with a "try again" button that retries from the design cards and reference sheets. Only missing pictures get "try again". A picture that was drawn but that the grown-up dislikes can only be left out, because Gutenberg pictures are shared between families.
- **Screens:** a signed-out visitor sees a landing page that shows how Wayleaf works and how to ask for an invite. After signing in, the home screen is the library, a grid of book covers. Clicking a book shows its reading groups. Clicking a group shows its chapter list, where chapters that already have a pack for the group's age range are marked ready, the open ones have a "make pack" button and the rest are locked.
- **Checking the chapter list:** Wayleaf cuts each new book into chapters automatically, and sometimes picks up things that aren't chapters, such as the table of contents or the Gutenberg license. When a book is added, the grown-up sees its chapter list once, with the entries that don't look like chapters already ticked, corrects the ticks and approves it. Ticked entries are only removed when the grown-up approves, so a misclick can be unticked first. A chapter cut in the wrong place, such as chapter 3 running into chapter 4, can't be fixed in the first version. For a Gutenberg book, only the first grown-up to add it does this check. If two grown-ups approve at once, or one approves from an out-of-date page, the first approval stands and the other is told plainly that their ticks were not applied and that the book kept the chapter list already approved.
- **Chapter list locks:** once a book's first pack has been made, its chapter list can no longer be changed, so existing packs always match their chapters.
- **Signing in:** with Google only, for now. Email and password can be added if families ask for it.
- **First visit:** a new grown-up gets to their first pack in three steps. First, pick a book: search the Gutenberg books already in Wayleaf, with a shortlist of well-loved classics shown before they type, or upload one, including a Gutenberg EPUB downloaded from the link Wayleaf shows when search finds nothing. Second, create a reading group for that book: a name and an age range. Third, see the chapter list, with a hint to click chapter 1 and make the first pack.
- **Pack layout:** one PDF per chapter. It opens with the grown-up's one-page reading guide, followed by the kids' pages. Each page is marked "for the grown-up" or "for the kids", so a grown-up can print only some of the pages.
- **App look and feel:** the app is for grown-ups, so it is clean and professional and follows good design practice. Any childlike touches stay subtle and never distract. The playfulness lives on the printed pages.
- **Devices:** laptop first, because that is where families print. The app still works on a phone.
- **Audience:** parents reading at home come first. Teachers and classrooms come later.
- **Reader:** a grown-up reads aloud and the kids listen.
- **Per chapter pack** (quick, no long activities):
  - 3–5 images in total: scene visuals and character introductions. Several characters can share one image, for example the dwarves arriving together.
  - Listen-for cues, like "clap when Gandalf speaks".
  - One coloring page, for the 4 to 5 and 6 to 7 age ranges only. The 8 to 10 and 11 to 13 age ranges get none, which also saves one image per chapter. Nothing replaces it one for one: each age range gets its own mix from the activity list below.
  - One "what happens next?" question at the end.
- **Character consistency:** simple faces. Kids recognise a character by signature clothing colours, a prop and a silhouette, all recorded in that character's design card. Each character gets a character sheet, which every later image uses as a reference.
- **Place and object consistency:** places and objects that come back across chapters get a design card and a reference sheet too, the same way characters do. For example, Dorothy's farmhouse or the Yellow Brick Road. Every image that shows one uses its sheet as a reference, so it looks the same from chapter to chapter.
- **Coloring pages:** the character's name is printed underneath each character, and nothing else.
- **Delivery:** paper first. Each chapter pack is a printable PDF that the family prints and uses at the table. The app is where the grown-up sets up reading groups, picks books and prints packs. There is no on-screen reading mode for now.
- **Users:** the grown-up only. Kids never use the app. It is a tool for parents to organise reading sessions with their kids.
- **Sessions:** one chapter is read in one sitting.
- **Pricing:** a very cheap subscription. The free tier gets most activities (roughly 80%) and subscribers get all of them. The exact split is decided later.
- **Books:** both sources stay open, Gutenberg classics and uploaded books, because we don't know yet which families will use more. Watch real usage before favouring one.
- **Spoilers:** content is shown only up to the chapter the pack is for. Every picture in a pack shows only what is in that chapter: no later events, and no costumes, looks or places the chapter doesn't have. A character whose look changes later in the book needs a separate sheet for each look.
- **Scary scenes:** every age range gets the same set of pictures, and every picture starts included. The grown-up leaves out any they find too scary. Automatic flagging is not built yet: the idea is for Claude to mark a scene as frightening from the chapter text when it plans the scene, before anything is drawn. If a trial shows that is reliable, flagged pictures would start left out for the 4 to 5 age range.
- **Kids' personal data:** Wayleaf stores nothing about the kids. The grown-up writes names on the printouts by hand.
- **Black and white printing:** every pack must also print well in black and white, for families who print without colour.
- **AI models:** direct API accounts with each company, with no middleman such as OpenRouter. The app has one `Ai::Client` with a small adapter per company. Each task names its model in config as `provider:model`, so swapping to a model whose company already has an adapter means changing one setting. Start with Anthropic (text) and Google (images). Add OpenAI or FLUX adapters only if we want to compare against them.

## Activities

**Rule: playful, never homework.** Anything that feels like a quiz, a worksheet or a school exercise is out. That rules out comprehension questions, word puzzles, and fill-in or retell tasks.

### Activity types

Talk prompts follow **CROWD**, the five prompt types from dialogic reading research ([Whitehurst, Reading Rockets](https://www.readingrockets.org/topics/early-literacy-development/articles/dialogic-reading-effective-way-read-aloud-young-children)). In dialogic reading, the grown-up doesn't just read: they prompt the kids to join in, then build on what they say.

- **C, Completion:** the grown-up leaves the end of a sentence open and the kids fill it in. "And the dog's name was…" "Nana!"
- **R, Recall:** the kids remember what already happened. "What did Peter lose last time?"
- **O, Open-ended:** a question with no single right answer, often about a picture. "What do you think is happening here?"
- **W, Wh- questions:** who, what, where, when, why, usually about something concrete. "Whose umbrella is this?"
- **D, Distancing:** linking the story to the kids' own lives. "What would you do if a boy flew in your window?"

Two more labels in the table:

- **TPR (total physical response):** the kids answer a cue word with a body movement or a sound, like flapping their arms at "fly".
- **DR-TA (Directed Reading-Thinking Activity):** predict, keep reading, then find out if you were right.

Not every activity is a talk prompt. Triggers, making, play and the across-the-book items sit outside CROWD.

### Activities by age range

| Activity | Type | 4–5 | 6–7 | 8–10 | 11–13 |
|---|---|:-:|:-:|:-:|:-:|
| **Before reading** | | | | | |
| Picture walk (guess the scene from one or two opening pictures) | O | ✓ | ✓ | ✓ | |
| Last time on… (a three-picture recap) | R | ✓ | ✓ | ✓ | ✓ |
| Meet the new character (a character card) | W | ✓ | ✓ | ✓ | |
| Word to listen for | vocab | | ✓ | ✓ | ✓ |
| **During reading (scored)** | | | | | |
| Listen-for cues | TPR | ✓ | ✓ | ✓ | ✓ |
| Sound effects on cue words | TPR | ✓ | ✓ | ✓ | |
| Action moves | TPR | ✓ | ✓ | | |
| Hold up the matching scene card | R | ✓ | ✓ | | |
| Listening bingo (pictures for 4–5) | trigger | ✓ | ✓ | ✓ | |
| Counting a word | trigger | | ✓ | ✓ | ✓ |
| Finish the line (kids say a repeated phrase) | C | ✓ | ✓ | | |
| Pause and predict | O, DR-TA | ✓ | ✓ | ✓ | ✓ |
| **After reading** | | | | | |
| What happens next? | O, DR-TA | ✓ | ✓ | ✓ | ✓ |
| Put the scene cards in order | R | ✓ | ✓ | | |
| Whose is this? (props to owners) | W | ✓ | ✓ | | |
| Who said it? | R | | | ✓ | ✓ |
| Word of the chapter | vocab | | ✓ | ✓ | ✓ |
| **Thinking and talking** | | | | | |
| What would you do? | D | ✓ | ✓ | ✓ | ✓ |
| Would you rather | D | ✓ | ✓ | ✓ | ✓ |
| Was it fair? | O | | | ✓ | ✓ |
| Another point of view | O | | | ✓ | ✓ |
| Then and now | D | | | ✓ | ✓ |
| Big questions | D | | | | ✓ |
| Guess now, check next chapter (said out loud, never written) | O, DR-TA | | | ✓ | ✓ |
| **Making** | | | | | |
| Draw what happens next | making | ✓ | ✓ | ✓ | |
| Puppet or mask cut-out | making | ✓ | ✓ | | |
| Design your own (a map, a fairy) | making | | ✓ | ✓ | ✓ |
| Comic strip with empty speech bubbles | making | | | ✓ | ✓ |
| Act it out | making | ✓ | ✓ | ✓ | ✓ |
| **Play** | | | | | |
| Home scavenger hunt | play | ✓ | ✓ | | |
| Charades | play | | ✓ | ✓ | ✓ |
| **Across the book** | | | | | |
| Character collection cards | — | ✓ | ✓ | ✓ | ✓ |
| Story map | — | | ✓ | ✓ | ✓ |
| Timeline | — | | | ✓ | ✓ |
| Who's who web | — | | | ✓ | ✓ |
| Reading passport with printable badges | — | ✓ | ✓ | ✓ | ✓ |

Cut: shadow match, feelings faces, cause and effect, retell, word search, crossword, unscramble, fill in the blank, adjectives, old words glossary, maze, dot-to-dot, I spy, jigsaw, spot the difference, fact corner (fictional places can't be fact-checked), make-it crafts, true or false, rhyme time, letter to a character.

**Points for triggers.** Each trigger activity is worth points, for example 5 for clapping when a character speaks and 10 for the bingo line. Wayleaf only gives the point values and the team target. The grown-up keeps score their own way while reading, and can write totals into the printable reading passport. The grown-up picks one of two modes per group:

- **Everyone for themselves:** each kid scores on their own, and the top scorer wins the chapter.
- **Team:** the kids score together towards one target, for example 50 points. The target is set per chapter from the points that chapter can give, because how often a cue word comes up depends on the chapter.

A single child gets no special rule. They just collect points.

**Team mode design**, based on cooperative games and cooperative-learning research:

- **The whole group wins or loses together.** One shared pot, as in [Hoot Owl Hoot!](https://ultraboardgames.com/hoot-owl-hoot/game-rules.php) and the "single product" goal in [cooperative learning](https://serc.carleton.edu/introgeo/cooperative/whatis.html).
- **Each kid still earns their own points.** "Learn together, perform alone": every point comes from one kid's own action, even though it goes into the shared pot ([SERC](https://serc.carleton.edu/introgeo/cooperative/whatis.html), [STAD](https://en.wikipedia.org/wiki/Student_teams-achievement_divisions)).
- **Triggers are physical and happen in real time,** so one kid can't run the game for the others ("quarterbacking"). Nobody can clap for someone else ([Miller 2021](https://escholarship.org/uc/item/5vq7b72b)).
- **No shared trigger the fastest kid can sweep.** A shared bingo card that one quick kid fills in alone turns team mode into a solo game.
- **Each kid owns a cue.** Every kid gets their own cue card, and its points go into the shared pot. For 4 to 5 the cue is a picture everyone can see. For 11 to 13 it can be secret, which adds to the fun.
- **Tiers, not pass or fail.** Bronze, silver and gold, each with a name themed on the book, as in Hanabi's named endings ("Honorable attempt" up to "Legendary"). A near miss still earns a named result ([Hanabi rules](https://officialgamerules.org/game-rules/hanabi-rules/)).
- **The target is fixed per chapter, never compared with other groups.**
- **Age ranges differ by how much it takes, not by different rules.** For 4 to 5, gold needs a smaller share of the chapter's possible points and the track has fewer, bigger cells with pictures. For 11 to 13, gold is hard and the track is finer. The exact shares are a guess until tested.
- **A printed sunrise track.** A strip along the bottom of the grown-up's page with one cell per few points and the tier stars marked on it. The grown-up colours it in while reading. The end of the chapter is the finish line.
- **Avoid:** announcing a prize for gold, a single pass or fail line, a "most valuable player" inside team mode, and banning talk to stop one kid taking over.

**Rewards and the overjustification effect.** A meta-analysis ([Deci, Koestner and Ryan 1999](https://depts.washington.edu/techdocs/papers/deciExtrinsicRewardsAndIntrinsicMotivation99.pdf)) found that rewards kids expect for taking part lower their interest, more for children than for adults. Unexpected rewards had no such effect. So passport badges are never announced in advance. They are a surprise the grown-up hands out afterwards. Praise did not raise children's interest either, so don't rely on it as the reward.

## Vocabulary

Terms we use when prompting agents and designing activities.

- **Dialogic reading and CROWD.** The adult reads, prompts the child and builds on the answer. The five prompt types are **C**ompletion, **R**ecall, **O**pen-ended, **W**h- questions and **D**istancing (linking the story to the child's life). Every activity on our list fits one of them. Full definitions with examples are under Activity types. Activity generation should tag each prompt with its type. [Reading Rockets](https://www.readingrockets.org/topics/early-literacy-development/articles/dialogic-reading-effective-way-read-aloud-young-children)
- **Listening level vs reading level.** Kids understand more by ear than by eye until about age 13. Age ranges follow listening level. [Shanahan on Literacy](https://www.shanahanonliteracy.com/blog/does-a-listening-deficit-predict-a-reading-deficit)
- **Overjustification effect.** Rewards kids expect can lower their own interest. In the product: badges are surprises, never announced in advance (see Rewards under Activities). [Greene, Lepper and Nisbett 1973, summary](https://journals.lib.sfu.ca/index.php/sfuer/article/download/371/242/1037)
- **Total physical response.** Answering words with body movements. Our action and sound cues. [BYU](https://methodsoflanguageteaching.byu.edu/total-physical-response)
- **DR-TA.** Predict, read on, confirm or revise. Our "pause and predict", "guess and check" and "what happens next?". [Reading Rockets](https://www.readingrockets.org/classroom/classroom-strategies/directed-reading-thinking-activity-drta)
- **Picture walk.** Looking at pictures before reading, to warm up. [Children's Literacy Initiative](https://cli.org/blog/warming-up-with-a-picture-walk)
- **Model sheet and height lineup.** Animation's reference drawing that keeps a character on-model. Wayleaf also makes a lineup of the main cast to scale (Peter is exactly Wendy's height) and passes it to every image that shows two or more characters, so relative sizes stay the same. [Wikipedia](https://en.wikipedia.org/wiki/Model_sheet)
- **Gamification.** Game design elements in a non-game setting. Team mode design under Activities follows the cooperative games and cooperative-learning research. [Deterding et al. 2011, summary](https://www.gbl.uzh.ch/quartz/references/Deterding-et-al.-(2011))
- **Subject-driven generation.** Keeping one subject the same across generated images. Our reference images do this. The LoRA idea under Later is the fine-tuning version. [DreamBooth](https://arxiv.org/abs/2208.12242)
- **Story Sacks.** Our closest neighbour: a picture book in a bag with props and activities for parents. [Tes](https://www.tes.com/news/sacks-fun-offera-novel-approach-stories)

## Later

- **Other languages:** books and packs in languages other than English.
- **LoRA per character:** train a small custom model for each main character, for stronger consistency than reference images give. Only if reference images aren't good enough.
- **Mixed-age groups:** several age ranges in one group, with readers side by side.
- **Teachers and classrooms.**

## Image trial results (2026-12-20)

We tested whether image models keep characters recognisable. Claude Opus 5.5 read chapters 1 to 3 of *The Wonderful Wizard of Oz* and wrote 9 design cards and 15 scenes. Google's image models then drew 27 images per run. Runs: Nano Banana 2 (`gemini-3.1-flash-image`) for ages 5 to 7 and 11 to 13, and Nano Banana Pro (`gemini-3-pro-image`) for ages 5 to 7.

- **Character consistency holds.** Each character sheet was passed as a reference image to every scene. Characters kept their signature colours and props in all 15 scenes of every run.
- **Model choice:** Nano Banana 2. Pro made the same kinds of mistakes in this test, plus its own, and costs more. A median image took 11 seconds.
- **Places and objects need reference sheets too.** The farmhouse had no sheet and changed colour between chapters.
- **Coloring pages lose colour cues.** In line art, Toto (black fur) was drawn as a white dog twice. The name under each character keeps them identifiable. Design cards should give each character a shape cue that works without colour.
- **Text:** names under characters rendered correctly every time. Prompts must forbid any other text, because models added sound words like "WOOF!".
- **Age styles** were clearly distinct between the two age ranges.
- The image API returns JPEG data.

### Second trial: *Peter Pan* (2026-12-20)

Same setup with the new rules: place sheets, no coloring for 11 to 13, no stray text. Chapters 1 to 3, Nano Banana 2, ages 4 to 5 and 11 to 13.

- **Place sheets fixed the drift.** The nursery (cuckoo clock, pink curtains, fireplace, three beds, Nana's kennel) and the street (terraced houses, red door, lamp posts) looked the same in every scene, in both age ranges.
- **The image model refuses some famous character names.** Gemini blocked images whose prompt named "Peter Pan", even though the book is public domain, including scenes Peter is not in, because the book title was in every prompt. Fix, tested: when an image is refused, retry once with the title and every character name swapped for neutral labels ("character 1"), keeping the design cards and reference sheets. That unblocked Peter's sheet in both age ranges and the scenes around him, and his scenes then matched his sheet. Coloring pages are the exception, because the model prints the names. There the names should be added by us after drawing, not by the model.
- **A refused sheet breaks consistency silently.** Scenes still render without the missing reference. If the nameless retry also fails for a main character, stop and report instead of drawing that character freehand.
- **Some refusals are about the action, not the name.** "Nana springs at Peter" (a dog lunging at a child while the mother screams) stayed blocked without names. A second fallback could ask Claude to re-describe the moment more gently.
- **Not everything is a place.** The analysis treated Peter's shadow as a place. Objects need their own category, or the analysis prompt should say what counts as a place.
- **Stray text dropped but didn't vanish.** "PETER" appeared on a thought bubble map and "NANA'S" on a dog bowl. Coloring pages printed only names, but one labelled the same character twice and drew Peter with Tinker Bell's wings.
