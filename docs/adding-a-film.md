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

Add a file to `Library/Cameras`. The fields are described in `Camera.swift`. The first film and the first aspect are the defaults. Add a model for the id in [Tools/Artwork](../Tools/Artwork). Film cameras live in `cameras.py`, digital and instant cameras in `special.py`, and video cameras in `movies.py`.

## Render the artwork

The app ships with rendered PNGs. Blender is only needed when changing the artwork. Film packs use the film's name, ISO, kind and label colours.

From the project root, run Blender 5.3 in the background with a sample count and the ids to render. Use `icon` for the home-screen icon. Leave out the ids to rebuild the whole set.

```sh
blender -b --factory-startup --python-exit-code 1 -P Tools/Artwork/render.py -- 28 weekender apricot-200
```

Check the changed image sets in `App/Assets.xcassets` and include them with the model or film changes. The labels use Arial Bold on macOS and Blender's built-in font elsewhere.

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
