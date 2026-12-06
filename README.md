# %arizona

What a can of AriZona Green Tea really costs, printed on the can. An inflation gauge.

Only the flagship Green Tea with Ginseng and Honey, in cans. Every price is normalized per fl oz
to one 22 oz Big Can, so a can that shrinks still reads as a price rise. The headline is the median,
set against the 99¢ printed on the can since 1992 and that 99¢ carried forward by CPI-U.

| source | what | counted |
|---|---|---|
| store | drinkarizona.com green tea listings: the drinks collection plus the single-can bundle listing (Shopify JSON, fetched one at a time; Shopify 429s parallel requests) | in stock |
| shelf | [Open Prices](https://prices.openfoodfacts.org) photographed shelf tags: AriZona (GS1 0613008) green tea with ginseng & honey, 15–24 oz, USD; newest per barcode per shop | last 365 days |
| kroger | [Kroger public Product API](https://developer.kroger.com): your app's client ID/secret and ZIP codes (⚙ in the Price Facts panel); 3 stores per ZIP, regular or sale price of the green tea cans at each | answered in the last 2 days |
| mine | prices you log from the Price Facts panel | last 365 days |
| CPI | BLS CPI-U all items, CUUR0000SA0 (public v1 API); 1992 annual average 140.3 | baseline |

Fetches every 6 hours (↻ fetches now).

## dev

```
|new-desk %arizona
|mount %arizona
./dev.sh                 # rsync desk/ into the dev comet and |commit
|install our %arizona
```

Owner-only JSON API under `/apps/arizona/api`: `GET /state`, `POST /refresh`, `POST /sighting {where price oz count date?}`, `POST /sighting/del {key}`, `POST /kroger {id secret zips}` (empty id turns it off, empty secret keeps the stored one).
