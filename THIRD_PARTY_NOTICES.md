# Third-Party Notices

## Pond Interface

KOVA's shell visual language (floating glass panels, soft shadows, rounded
controls, motion curves, and panel/field primitives) is adapted from
[Pond Interface](https://github.com/bflycomputer/pond-interface) by Butterfly
Interaction, Inc., licensed under the BSD 3-Clause License.

The full license text is included at
`licenses/BSD-3-Clause-Pond-Interface.txt` and is packaged into KOVA at
`/usr/share/kova/licenses/`.

KOVA does not redistribute Pond's proprietary fonts (Pond Gramercy) or its
brand assets. KOVA uses Inter and JetBrains Mono and its own monochrome + lime
design tokens.

## TermWall

KOVA includes TermWall v0.2.0-alpha.2 as a standalone package. TermWall is
vendored from commit `f6d13ba` of https://github.com/NathanOyewole/termwall.

TermWall has no LICENSE file in the repository. Redistribution follows the
upstream project's terms. TermWall depends on `bash`, `coreutils`, `curl`, `jq`,
and `kitty` at runtime.

The TermWall source files are packaged at:
- Binary: `/usr/bin/termwall`
- Libraries: `/usr/lib/termwall/`
