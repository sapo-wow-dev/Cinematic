# Range Vision: a simpler distance text (built 2026-12-30, not committed)
Asked by the user, 2026-12-30: "< 5, > 5, > 10, > 15, > 20 etc." as a fine tuning option. Mock: Tools/range-vision-yards-mock.html.

- Where: a place > Look > Distance > Fine tuning, a first line "Distance text". Each place its own, as Size is.
- Choices, shown as they look: "10–15 yd" (today's, stays the default for everyone), "> 10 yd", "> 10".
- Under 5 is "< 5" and past the longest "> 40", as today. In French and other metric languages, "m" as now.
- Retail also checks 8 yd: 8 to 10 away says "> 5", so the steps are the same on both games.
- Setting: rangeYards<Place>Text: "range" (today's), "over", "bare". New key with today's look as its default: no migration.
- Code: Visions/RangeYards.lua Words(near, far, known, how); RangeMarks.lua keeps the bracket and writes each place's own text;
  RangeStage.lua's picture; the Distance tile; one line in RangePage.lua.
- Performance: each text is made once and kept. The game is asked no more often than now.
- Tests: rangepage (the line, its three choices, only for Distance), a matrix of every step by choice, place and client; the Menu Lab
  for long languages; one short game step.
