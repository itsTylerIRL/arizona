# %arizona

A live price index for AriZona iced tea, drawn on the can.

Every reference price the ship can reach is normalized to one 22 oz big can
(price ÷ fl oz × 22). The index is the median of those, set against the 99¢
printed on the can.

| source | what | in the index |
|---|---|---|
| store | drinkarizona.com drinks collection (Shopify JSON): 12-packs, juice boxes, tall boys | in stock |
| shelf | [Open Prices](https://prices.openfoodfacts.org) photographed price tags for AriZona barcodes (GS1 0613008 / 8718612), newest per barcode per shop | USD, last 365 days |
| mine | prices you log from the form at the bottom | last 365 days |

Fetches every 6 hours (↻ fetches now). Index snapshots and every observed price are kept, so the chart grows over time.

## dev

```
|new-desk %arizona
|mount %arizona
./dev.sh                 # rsync desk/ into the dev comet and |commit
|install our %arizona
```

Owner-only JSON API under `/apps/arizona/api`: `GET /state`, `POST /refresh`, `POST /sighting {name where price oz count date?}`, `POST /sighting/del {key}`.
