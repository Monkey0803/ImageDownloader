# @yostar/keyline-icons

A local HarmonyOS HAR with one ArkTS component for each of the 2,429 rounded stroke icons in the pinned Keyline Icons source. Each component embeds its original SVG markup and renders it with ArkUI Image, preserving multiple paths, stroke and fill attributes, and fill rules. The app ships only components it imports directly; it does not include the full catalogue as runtime assets.

## Search and use an icon

Browse the [Keyline Icons catalogue](https://keylineicons.com/icons), or search by name from the repository root:

```sh
node keyline-icons/tools/search-icons.cjs wifi
```

Use the per-icon import path printed by the search tool. The explicit path allows the ArkTS build to include only the referenced icon component:

```ts
import { WifiIcon } from '@yostar/keyline-icons/src/main/ets/icons/wifi';

WifiIcon({ iconSize: 20, iconColor: $r('app.color.brand') });
```

`iconSize` is in vp. `iconColor` accepts a HarmonyOS `ResourceColor`. The component uses the same color for the icon's strokes and filled details.

The app consumes this module through a local `file:` dependency. No runtime network access is used.

## Regenerate from upstream

The generated catalogue is pinned to the commit recorded in `catalog.json`. To regenerate from an existing upstream checkout:

```sh
node keyline-icons/tools/generate-icons.cjs --source /path/to/keyline-icons/icons/stroke
node keyline-icons/tools/generate-icons.cjs --source /path/to/keyline-icons/icons/stroke --check
```

Without `--source`, the generator fetches the pinned upstream archive. Generated ArkTS components and `Index.ets` must not be edited by hand.

## License

The icons are distributed under MIT. See [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md).
