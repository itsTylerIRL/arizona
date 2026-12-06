# %arizona

What a can of AriZona Green Tea really costs, printed on the can. An inflation gauge.

Only the flagship Green Tea with Ginseng and Honey, in cans. Every price is normalized per fl oz
to one 22 oz Big Can, so a can that shrinks still reads as a price rise. The headline is the median,
set against the 99¢ printed on the can since 1992 and that 99¢ carried forward by CPI-U.

| source | what | counted |
|---|---|---|
| store | drinkarizona.com green tea listings: the drinks collection plus the single-can bundle listing (Shopify JSON, fetched one at a time; Shopify 429s parallel requests) | in stock |
| shelf | [Open Prices](https://prices.openfoodfacts.org) photographed shelf tags: AriZona (GS1 0613008) green tea with ginseng & honey, 15–24 oz, USD; newest per barcode per shop | last 365 days |
| kroger | [Kroger public Product API](https://developer.kroger.com): 3 stores per ZIP, regular or sale price of the green tea cans at each. Keys and ZIPs come from `kroger.txt` on the desk (below) | answered in the last 2 days |
| web | [SerpApi](https://serpapi.com): Google Shopping, Walmart and Amazon searches, once a day (≈90 searches/month). Pack counts ("Pack of 24", "24 Pack") are parsed; anything outside 30¢–$6 per 22 oz is dropped. Key comes from `serp.txt` on the desk | last 2 days |
| mine | prices you log from the Price Facts panel | last 365 days |
| CPI | BLS CPI-U all items, CUUR0000SA0 (public v1 API); 1992 annual average 140.3 | baseline |

Fetches every 6 hours (↻ fetches now).

Public at https://urbit.tylerirl.com/arizona (also /apps/arizona for Landscape). The page and its data are public; logging prices and fetching are the owner's.

## Kroger keys

The agent reads `/kroger/txt` from its own desk on each fetch. It is never served and is git-ignored:

```
id: <client id>
secret: <client secret>
zips: 45202 98101
```

On ~raddem-tidwyt, `./deploy/raddem.sh keys` asks for them, writes the file into the mounted desk (mode 600) and commits.

SerpApi works the same way: `serp.txt` holds `key: <api key>`, set with `./deploy/raddem.sh serp`.

## deploy

```
./deploy/raddem.sh          # first install on ~raddem-tidwyt
./deploy/raddem.sh update   # push code (leaves kroger.txt alone)
./deploy/raddem.sh keys     # set the Kroger keys and ZIPs
./deploy/raddem.sh serp     # set the SerpApi key
```

## dev

```
|new-desk %arizona
|mount %arizona
./dev.sh                 # rsync desk/ into the dev comet and |commit
|install our %arizona
```

JSON API under `/apps/arizona/api`: `GET /state` (public), `POST /refresh`, `POST /sighting {where price oz count date?}`, `POST /sighting/del {key}`. The POSTs are owner-only.
