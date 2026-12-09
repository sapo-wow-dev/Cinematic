# Checkups

The release code audit and player impact audit, done between releases on the
commits since the last checkup (/checkup skill). `python -I Tools/release-audit.py base`
reads this file: the release audit starts at the end of the last checkup.
Each section's header is `## YYYY-MM-DD <start>..<end>`; each item
`- [finding open|fixed <hash>|dropped]` or `- [flag ask|decided: <choice>]`.
