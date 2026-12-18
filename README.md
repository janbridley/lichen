# lichen

A macOS screensaver based on the MS-DOS virus
["lichen"](https://archive.org/details/virus-dos-lichen-1024-example). Requires macOS 14
or later on Apple silicon.

![lichen](static/lichen_2x_2x_20fps_opt.gif)

## Mathematics and Python Implementation

*lichen* is a cellular automaton on a pixel grid initialized with a single pixel of
value `0x1E`. On each simulation step, a random pixel index is chosen and modified
according to the following rules:

```python
if image[pixel_idx] == 0x00:
    continue
image[pixel_idx] -= 1
if image[pixel_idx] < 0x17:
    continue
# Spread to neighbors, respecting a horizontal periodic boundary
for neighbor_idx in (up, down, left, right):
    if 0 <= neighbor_idx < TOTAL_PIXELS and image[neighbor_idx] == 0:
        image[neighbor_idx] = 0x1E
```

The add-rotate generator for the simulation uses the original DOS seed (`esi = 0x361`)
and can be implemented as follows. Note that this assumes we have an output resolution
less than ~1 Megapixel. For larger images, the mask `0x000FFFFF` must be increased --
however, it may take many steps to randomly select the initial nonzero pixel, resulting
in a long gap before we observe changes to the simulation state. In these cases, it is
useful to jump the generator to a state that modifies the desired pixel, or implement
additional logic to randomly select only non-zero pixels. Note that doing so does change
the dynamics of the original virus, so this implementation chooses to faithfully
represent both the original resolution and simulation rules. When run as a screensaver,
the OS expands the image buffer to the correct display resolution.

```python
MAGIC_CONST = 0x5A6A6D6C
pixel_idx = TOTAL_PIXELS
while pixel_idx >= TOTAL_PIXELS:
    esi = (esi + MAGIC_CONST) & 0xFFFFFFFF
    esi = ((esi >> 1) | (esi << 31)) & 0xFFFFFFFF
    pixel_idx = esi & 0x000FFFFF  # The 320×200 screensaver uses 0xFFFF
```

## Developer Instructions

```bash
# Rebuild and install from the repository root with Apple's Command Line Tools
make install
```

On first install, open `/Applications/Lichen.app` and select Lichen in System Settings.
Run `open -a ScreenSaverEngine` to preview the selected screensaver.
