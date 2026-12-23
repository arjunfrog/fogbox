# Adding a film or a camera

You can do this on a Mac without a phone and without writing Swift.

## A film

Add a file to `FilmKit/Sources/FilmKit/Library/Films`, for example `220-overcast-200.json`. The number sets the order and the rest becomes the id. List only what differs from the defaults in `Film.swift`, which also explains the units. A misspelt key is an error, not a silent no-op.

```json
{
  "name": "Overcast 200",
  "note": "Soft and cool, for flat light.",
  "iso": 200,
  "kind": "negative",
  "label": ["#C9D3D6", "#41525A"],
  "curve": {
    "contrast": [0.15, 0.152, 0.155],
    "black": [0.04, 0.045, 0.055]
  },
  "balance": [-0.06, 0, 0.08],
  "saturation": 0.9,
  "grain": { "amount": 0.04, "size": 14 }
}
```

Then add `overcast-200` to the `films` list of each camera that should take it.

## A camera

Add a file to `Library/Cameras`. The fields are described in `Camera.swift`. The first film and the first aspect are the defaults. Then add a drawing for the id in `App/Art`.

## Look at it

`filmlab` develops pictures from the command line:

```sh
cd FilmKit
xcodebuild -scheme filmlab -destination 'platform=macOS' -derivedDataPath build -configuration Release build
alias filmlab=build/Build/Products/Release/filmlab

filmlab list
filmlab print weekender in.jpg out.jpg film=overcast-200 leak=0.8
filmlab films weekender in.jpg sheet.jpg     # every film in one camera
filmlab sheet in.jpg sheet.jpg               # every camera
```

Useful options: `size`, `seed`, `stamp`, `frame`, `leak`, `ev`, `warmth`, `lens`, `flash`, `gel`, `film`, `second`, `time` and `columns`.

Try at least a sunny street, skin, a dim interior and neon at night. A look that only works on one of them is usually too strong.

## Names

Use names you made up. Do not use the names, logos, label colours or body designs of real brands, or anything taken from another app.
