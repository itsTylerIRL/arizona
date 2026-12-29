::  arizona: what a can of arizona green tea really costs, as an
::  inflation gauge.
::
::    only the flagship green tea with ginseng and honey, in cans. every
::    price is normalized per fl oz to one 22 oz big can (price / fl oz
::    * 22), so a can that shrinks still reads as a price rise. the
::    index is the median; it is set against the 99¢ printed on the can
::    since 1992, and that 99¢ carried forward by cpi-u.
::
::      store     drinkarizona.com green tea listings (shopify json)
::      crowd     open prices (prices.openfoodfacts.org): photographed
::                shelf tags, one ref per barcode per shop, newest wins
::      kroger    kroger public product api (client credentials): shelf
::                price at stores near each zip. the keys and zips live
::                in /kroger/txt on this desk, written on the ship's
::                host and never served or kept in git:
::
::                  id: <client id>
::                  secret: <client secret>
::                  zips: 45202 90210
::      serp      serpapi (google shopping, walmart, amazon), once a day,
::                key in /serp/txt on this desk ("key: ..."), same rules
::                as kroger's: written on the host, never served or in git
::      sighting  prices the owner logs by hand
::      cpi       bls cpi-u all items (CUUR0000SA0), monthly
::
::    served at /apps/arizona (landscape) and /arizona (the clearweb
::    page). the page and GET .../api/state are public; the rest of the
::    api is the owner's:
::
::      GET   /state             refs, per-ref price history, index history
::      POST  /refresh           fetch every source now
::      POST  /sighting          {name where price oz count date?}
::      POST  /sighting/del      {key}
::
/+  default-agent, dbug, server, fresh
|%
+$  ref
  $:  key=@t
      src=@tas                         ::  %store %crowd %kroger %serp %sight
      name=@t
      where=@t
      url=@t
      cents=@ud                        ::  shelf price, hundredths of cur
      cur=@t
      oz=@ud                           ::  fl oz per unit, tenths
      count=@ud                        ::  units in the pack
      sale=?
      live=?                           ::  in stock (store) / current
      seen=@da
  ==
+$  snap  [at=@da all=@ud store=@ud crowd=@ud sight=@ud n=@ud]
+$  snap-1  [at=@da all=@ud store=@ud crowd=@ud kroger=@ud sight=@ud n=@ud]
+$  snap-2
  [at=@da all=@ud store=@ud crowd=@ud kroger=@ud serp=@ud sight=@ud n=@ud]
+$  store  [id=@t where=@t]
+$  versioned-state  $%(state-0 state-1 state-2 state-3)
+$  state-0
  $:  %0
      refs=(map @t ref)
      hist=(map @t (map @da @ud))
      index=(list snap)
      codes=(list @t)
      busy=@ud
      timer=(unit @da)
      last=@da
      next=@ud
      error=@t
  ==
::  state-1: green tea only, plus cpi
::
+$  state-1
  $:  %1
      refs=(map @t ref)
      hist=(map @t (map @da @ud))      ::  key -> observed prices
      index=(list snap)                ::  newest first
      codes=(list @t)                  ::  open prices barcodes to fetch
      busy=@ud
      timer=(unit @da)
      last=@da
      next=@ud                         ::  sighting ids
      error=@t
      cpi=(map @da @ud)                ::  month -> cpi-u * 1000
  ==
::  state-2: kroger
::
+$  state-2
  $:  %2
      refs=(map @t ref)
      hist=(map @t (map @da @ud))
      index=(list snap-1)
      codes=(list @t)
      busy=@ud
      timer=(unit @da)
      last=@da
      next=@ud
      error=@t
      cpi=(map @da @ud)
      kroger=(unit [id=@t secret=@t])  ::  the owner's kroger app keys
      zips=(list @t)
      stores=(list store)              ::  found near the zips, kept
      token=@t
      token-exp=@da
      kq=(list @t)                     ::  kroger stores to search
  ==
::  state-3: serpapi
::
+$  state-3
  $:  %3
      refs=(map @t ref)
      hist=(map @t (map @da @ud))
      index=(list snap-2)
      codes=(list @t)
      busy=@ud
      timer=(unit @da)
      last=@da
      next=@ud
      error=@t
      cpi=(map @da @ud)
      kroger=(unit [id=@t secret=@t])
      zips=(list @t)
      stores=(list store)
      token=@t
      token-exp=@da
      kq=(list @t)
      serp-last=@da                    ::  last serpapi round (daily)
  ==
+$  card  card:agent:gall
::
++  every       ~h6
++  max-busy    4
++  max-snaps   4.000
++  crowd-days  ~d365
++  store-url   'https://drinkarizona.com/collections/drinks/products.json?limit=250'
++  op-base     'https://prices.openfoodfacts.org/api/v1/'
::  green tea listings outside the drinks collection (single cans)
++  store-extra  `(list @t)`~['green-tea-20-oz-tall-boy' 'green-tea-22-oz-big-can']
++  cpi-url     'https://api.bls.gov/publicAPI/v1/timeseries/data/CUUR0000SA0'
++  cpi-1992    140.300                ::  cpi-u 1992 annual average * 1000
::  ferolito vultaggio's gs1 prefix; the brand search also turns up hot
::  sauce called arizona and the eu licensee's bottles
++  prefix      "0613008"
++  kr-base     'https://api.kroger.com/v1/'
++  kr-per-zip  3
++  serp-base   'https://serpapi.com/search.json?'
::  iris decodes once: %2520 goes out as %20
++  serp-q      'arizona%2520green%2520tea%2520ginseng%2520honey%2520can'
++  serp-every  ~d1
++  serp-days   ~d2                    ::  how long a serpapi price counts
--
::
%-  agent:dbug
=|  state-3
=*  state  -
^-  agent:gall
=<
|_  =bowl:gall
+*  this  .
    def   ~(. (default-agent this %|) bowl)
    hc    ~(. +> bowl)
++  on-init
  ^-  (quip card _this)
  =/  t  (add now.bowl ~s3)
  :_  this(timer `t)
  :~  [%pass /eyre/connect %arvo %e %connect [~ /apps/arizona] dap.bowl]
      [%pass /eyre/connect/public %arvo %e %connect [~ /arizona] dap.bowl]
      [%pass /tick %arvo %b %wait t]
  ==
++  on-save  !>(state)
++  on-load
  |=  old=vase
  ^-  (quip card _this)
  =/  o  !<(versioned-state old)
  =?  o  ?=(%1 -.o)
    :*  %2  refs.o  hist.o
        (turn index.o |=(s=snap `snap-1`[at.s all.s store.s crowd.s 0 sight.s n.s]))
        codes.o  busy.o  timer.o  last.o  next.o  error.o  cpi.o
        ~  ~  ~  ''  *@da  ~
    ==
  =?  o  ?=(%2 -.o)
    :*  %3  refs.o  hist.o
        %+  turn  index.o
        |=(s=snap-1 `snap-2`[at.s all.s store.s crowd.s kroger.s 0 sight.s n.s])
        codes.o  busy.o  timer.o  last.o  next.o  error.o  cpi.o
        kroger.o  zips.o  stores.o  token.o  token-exp.o  kq.o  *@da
    ==
  =.  state
    ?-    -.o
        %3  o
        %2  !!
        %1  !!
    ::  keep only the owner's sightings; everything else refetches
        %0
      =/  mine=(map @t ref)
        (my (skim ~(tap by refs.o) |=([k=@t r=ref] =(%sight src.r))))
      =/  mh=(map @t (map @da @ud))
        (my (skim ~(tap by hist.o) |=([k=@t *] (~(has by mine) k))))
      =|  n=state-3
      n(refs mine, hist mh, timer timer.o, next next.o)
    ==
  ::  drop stored prices whose product no longer passes the filter
  =.  refs
    %-  ~(rep by refs)
    |=  [[k=@t r=ref] m=(map @t ref)]
    ?:  &(?=(?(%kroger %crowd) src.r) (off-flavor:hc (cass (trip name.r))))  m
    (~(put by m) k r)
  ::  the clearweb path came after first installs; binding again is harmless
  =/  bind=card  [%pass /eyre/connect/public %arvo %e %connect [~ /arizona] dap.bowl]
  ?^  timer  [~[bind] this]
  =/  t  (add now.bowl ~s3)
  :_  this(timer `t)
  ~[bind [%pass /tick %arvo %b %wait t]]
++  on-poke
  |=  [=mark =vase]
  ^-  (quip card _this)
  ?.  ?=(%handle-http-request mark)  (on-poke:def mark vase)
  =+  !<([eyre-id=@ta req=inbound-request:eyre] vase)
  =^  cards  state  (handle:hc eyre-id req)
  [cards this]
++  on-watch
  |=  =path
  ^-  (quip card _this)
  ?:  ?=([%http-response @ ~] path)  `this
  (on-watch:def path)
++  on-arvo
  |=  [=wire =sign-arvo]
  ^-  (quip card _this)
  ?+    wire  (on-arvo:def wire sign-arvo)
      [%eyre %connect *]  `this
  ::
      [%tick ~]
    ?.  ?=([%behn %wake *] sign-arvo)  `this
    =/  t  (add now.bowl every)
    =^  cards  state  refresh:hc
    [[[%pass /tick %arvo %b %wait t] cards] this(timer `t)]
  ::
      [%pace @ ~]
    ?.  ?=([%behn %wake *] sign-arvo)  `this
    =/  n  (slav %ud i.t.wire)
    ?.  (lth n (lent store-extra))  `this
    :_  this
    [(listing:hc n)]~
  ::
      [%get *]
    ?.  ?=([%iris %http-response *] sign-arvo)  `this
    =/  res  client-response.sign-arvo
    ?:  ?=(%progress -.res)  `this
    =/  body=(unit json)
      ?.  ?=(%finished -.res)  ~
      ?.  =(200 status-code.response-header.res)  ~
      ?~  full-file.res  ~
      (de:json:html q.data.u.full-file.res)
    =^  cards  state  (take:hc t.wire body)
    [cards this]
  ==
++  on-peek
  |=  =path
  ^-  (unit (unit cage))
  ?+  path  (on-peek:def path)
    [%x %refs ~]   ``noun+!>(refs)
    [%x %index ~]  ``noun+!>(index)
  ==
++  on-agent  on-agent:def
++  on-leave  on-leave:def
++  on-fail   on-fail:def
--
::
|_  =bowl:gall
::
::  fetching
::
++  refresh
  ^-  (quip card state-3)
  ?:  (gth busy 0)  `state
  =.  error  ''
  =.  state  read-keys
  ::  shopify answers 429 to parallel requests: its fetches go one by one,
  ::  the collection first, then each listing in store-extra
  =^  kc  state  kr-start
  =^  sc  state  serp-start
  :_  state(busy (add busy 3), codes ~)
  %+  weld  (weld kc sc)
  :~  (get /get/store store-url)
      (get /get/cpi cpi-url)
      %+  get  /get/products
      %^  cat  3  op-base
      'products?brands__like=arizona&product_name__like=green&price_count__gte=1&size=100'
  ==
::
++  get
  |=  [=wire url=@t]
  ^-  card
  (get-with wire url ~)
++  get-with
  |=  [=wire url=@t hs=(list [@t @t])]
  ^-  card
  :*  %pass  wire  %arvo  %i  %request
      [%'GET' url (weld ~[['user-agent' 'arizona (urbit)'] ['accept' 'application/json']] hs) ~]
      *outbound-config:iris
  ==
::
++  take
  |=  [=wire res=(unit json)]
  ^-  (quip card state-3)
  =.  busy  ?:(=(0 busy) 0 (dec busy))
  =.  state
    ?+  wire  state
      [%store ~]       (take-store res)
      [%cpi ~]         (take-cpi res)
      [%handle @ ~]    (take-handle res)
      [%products ~]    (take-products res)
      [%prices @ ~]    (take-prices i.t.wire res)
      [%kr-loc @ ~]    (take-locations res)
      [%kr-prod @ ~]   (take-kroger i.t.wire res)
      [%serp @ ~]      (take-serp i.t.wire res)
    ==
  ::  a fresh token sets the store search going
  =^  kc  state
    ?.  ?=([%kr-token ~] wire)  `state
    (take-token res)
  =/  chain=(list card)
    ?+  wire  ~
      [%store ~]     (next-listing 0)
      [%handle @ ~]  (next-listing +((slav %ud i.t.wire)))
    ==
  =.  busy  (add busy (lent chain))
  =^  cards  state  fill
  =.  cards  :(weld kc chain cards)
  ?.  &(=(0 busy) ?=(~ codes) ?=(~ kq))  [cards state]
  =.  last  now.bowl
  [cards snapshot]
::
::  +fill: keep up to max-busy barcode requests going
::
++  fill
  ^-  (quip card state-3)
  =|  cards=(list card)
  |-
  ?:  (gte busy max-busy)  [cards state]
  ?:  ?=(^ kq)
    $(kq t.kq, busy +(busy), cards [(kr-search i.kq) cards])
  ?~  codes  [cards state]
  =/  url
    (rap 3 op-base 'prices?product_code=' i.codes '&size=100&order_by=-date' ~)
  $(codes t.codes, busy +(busy), cards [(get /get/prices/[i.codes] url) cards])
::
++  fail
  |=  what=@t
  ^+  state
  =.  error  ?:(=('' error) what (rap 3 error '; ' what ~))
  state
::
::  drinkarizona.com: one ref per product, the first variant's price
::
++  take-store
  |=  res=(unit json)
  ^+  state
  =/  ps  (field (fall res ~) 'products')
  ?.  ?=([%a *] ps)  (fail 'drinkarizona.com unreachable')
  =/  new=(list ref)  (murn p.ps store-ref)
  ?~  new  (fail 'drinkarizona.com returned no drinks')
  ::  products gone from the store stay listed, marked out of stock
  =.  refs
    %-  ~(urn by refs)
    |=  [k=@t r=ref]
    ?.  =(%store src.r)  r
    ?:  (lien store-extra |=(h=@t =(key.r (cat 3 'az:' h))))  r
    r(live |)
  =/  l=(list ref)  new
  |-
  ?~  l  state
  =/  old  (~(get by refs) key.i.l)
  =?  hist  |(?=(~ old) !=(cents.u.old cents.i.l))
    (add-hist key.i.l now.bowl cents.i.l)
  $(l t.l, refs (~(put by refs) key.i.l i.l))
::
::  +next-listing: wait a few seconds, then fetch listing n (+listing)
::
++  next-listing
  |=  n=@ud
  ^-  (list card)
  ?.  (lth n (lent store-extra))  ~
  [%pass /pace/(scot %ud n) %arvo %b %wait (add now.bowl ~s3)]~
++  listing
  |=  n=@ud
  ^-  card
  =/  h  (snag n store-extra)
  (get /get/handle/(scot %ud n) (rap 3 'https://drinkarizona.com/products/' h '.json' ~))
::
::  a single listing: /products/<handle>.json = {product: {...}}
::
++  take-handle
  |=  res=(unit json)
  ^+  state
  ?~  res  (fail 'store listing unreachable')
  =/  r  (store-ref (field u.res 'product'))
  ::  no ref: not green tea, or listed at $0 (the big can isn't sold online)
  ?~  r  state
  ::  this endpoint carries no stock flag; a nonzero price means for sale
  =.  live.u.r  &
  =/  old  (~(get by refs) key.u.r)
  =?  hist  |(?=(~ old) !=(cents.u.old cents.u.r))
    (add-hist key.u.r now.bowl cents.u.r)
  state(refs (~(put by refs) key.u.r u.r))
::
++  store-ref
  |=  p=json
  ^-  (unit ref)
  =/  title  (fall (str (field p 'title')) '')
  =/  handle  (fall (str (field p 'handle')) '')
  =/  vs  (field p 'variants')
  ?.  ?=([%a ^] vs)  ~
  =/  v  i.p.vs
  =/  c  (biff (str (field v 'price')) cents)
  ?~  c  ~
  ?:  =(0 u.c)  ~
  =/  [oz=@ud count=@ud]  (size title)
  ?:  =(0 oz)  ~
  =/  tt  (trip title)
  =/  cut  (find " | " tt)
  ::  the flagship only: "Green Tea | 20 oz. Tall Boy / 12-pack" etc
  ?~  cut  ~
  ?.  =("green tea" (cass (scag u.cut tt)))  ~
  :-  ~
  :*  (cat 3 'az:' handle)
      %store
      (crip (slag (add u.cut 3) tt))
      'drinkarizona.com'
      (cat 3 'https://drinkarizona.com/products/' handle)
      u.c
      'USD'
      oz
      count
      |
      =([%b &] (field v 'available'))
      now.bowl
  ==
::
::  open prices: arizona barcodes that have prices
::
++  take-products
  |=  res=(unit json)
  ^+  state
  =/  ps  (field (fall res ~) 'items')
  ?.  ?=([%a *] ps)  (fail 'open prices unreachable')
  =.  codes
    %+  murn  p.ps
    |=  p=json
    =/  c  (str (field p 'code'))
    ?~  c  ~
    ?.  =(prefix (scag 7 (trip u.c)))  ~
    =/  n  (cass (trip (fall (str (field p 'product_name')) '')))
    ?.  &(?=(^ (find "ginseng" n)) ?=(^ (find "honey" n)))  ~
    ?:  (off-flavor n)  ~
    c
  state
::
++  take-prices
  |=  [code=@t res=(unit json)]
  ^+  state
  =/  ps  (field (fall res ~) 'items')
  ?.  ?=([%a *] ps)  (fail (cat 3 'open prices failed for ' code))
  =/  new=(list ref)  (murn p.ps crowd-ref)
  |-
  ?~  new  state
  =*  r  i.new
  =.  hist  (add-hist key.r seen.r cents.r)
  =/  old  (~(get by refs) key.r)
  =?  refs  |(?=(~ old) (gte seen.r seen.u.old))
    (~(put by refs) key.r r)
  $(new t.new)
::
++  crowd-ref
  |=  p=json
  ^-  (unit ref)
  ?.  =([%s 'PRODUCT'] (field p 'type'))  ~
  =/  code  (str (field p 'product_code'))
  =/  c  (biff (nstr (field p 'price')) cents)
  =/  d  (biff (str (field p 'date')) ymd)
  =/  id  (nstr (field p 'id'))
  ?.  &(?=(^ code) ?=(^ c) ?=(^ d) ?=(^ id))  ~
  =/  prod  (field p 'product')
  =/  loc  (field p 'location')
  =/  lid  (fall (nstr (field p 'location_id')) '0')
  =/  qty  (biff (nstr (field prod 'product_quantity')) |=(t=@t (rush t dem)))
  =/  qu  (fall (str (field prod 'product_quantity_unit')) '')
  ::  grams are close enough to ml for iced tea
  =/  oz=@ud
    ?~  qty  0
    ?.  |(=('ml' qu) =('g' qu))  0
    (div (add (mul u.qty 100.000) 147.867) 295.735)
  ::  cans only: tall boy through big can, us dollars
  ?.  &((gte oz 150) (lte oz 240))  ~
  ?.  =([%s 'USD'] (field p 'currency'))  ~
  =/  name
    =/  a  (fall (str (field prod 'product_name')) '')
    ?.  =('' a)  a
    (fall (str (field p 'product_name')) u.code)
  =/  shop  (fall (str (field loc 'osm_name')) '')
  =/  city  (fall (str (field loc 'osm_address_city')) '')
  =/  cc  (fall (str (field loc 'osm_address_country_code')) '')
  :-  ~
  :*  (rap 3 'op:' u.code ':' lid ~)
      %crowd
      name
      (rap 3 shop ?:(=('' city) '' ', ') city ?:(=('' cc) '' ' ') cc ~)
      (cat 3 'https://prices.openfoodfacts.org/prices/' u.id)
      u.c
      (fall (str (field p 'currency')) 'USD')
      oz
      1
      =([%b &] (field p 'price_is_discounted'))
      &
      u.d
  ==
::
::  bls: Results.series[0].data[] = {year, period "M10", value "337.511"}
::
++  take-cpi
  |=  res=(unit json)
  ^+  state
  =/  ss  (field (field (fall res ~) 'Results') 'series')
  ?.  ?=([%a ^] ss)  (fail 'bls cpi unreachable')
  =/  ds  (field i.p.ss 'data')
  ?.  ?=([%a *] ds)  (fail 'bls cpi unreadable')
  |-
  ?~  p.ds  state
  =*  d  i.p.ds
  =/  y  (biff (str (field d 'year')) |=(t=@t (rush t dem)))
  =/  m  (biff (str (field d 'period')) |=(t=@t (rush t ;~(pfix (just 'M') dem))))
  =/  v  (biff (str (field d 'value')) |=(t=@t (bind (decimal (trip t) 3) head)))
  ?.  &(?=(^ y) ?=(^ m) ?=(^ v))  $(p.ds t.p.ds)
  ?.  &((gte u.m 1) (lte u.m 12))  $(p.ds t.p.ds)
  $(p.ds t.p.ds, cpi (~(put by cpi) (year [[& u.y] u.m [1 0 0 0 ~]]) u.v))
::
::  kroger
::
::  +read-keys: take keys and zips from /kroger/txt; when they change,
::  forget the token, the stores and the prices they found
::
++  read-keys
  ^+  state
  =/  pax  /(scot %p our.bowl)/[q.byk.bowl]/(scot %da now.bowl)/kroger/txt
  =/  kv=(map @t @t)
    ?.  .^(? %cu pax)  ~
    %-  ~(gas by *(map @t @t))
    %+  murn  .^(wain %cx pax)
    |=  l=@t
    =/  t  (trip l)
    =/  i  (find ":" t)
    ?~  i  ~
    `[(crip (cass (trim-sp (scag u.i t)))) (crip (trim-sp (slag +(u.i) t)))]
  =/  id  (~(gut by kv) 'id' '')
  =/  sec  (~(gut by kv) 'secret' '')
  =/  keys=(unit [id=@t secret=@t])  ?:(|(=('' id) =('' sec)) ~ `[id sec])
  =/  zs=(list @t)
    %+  scag  20
    %+  murn  (tokens (trip (~(gut by kv) 'zips' '')))
    |=  t=tape
    ?.  &(=(5 (lent t)) (levy t |=(c=@tD &((gte c '0') (lte c '9')))))  ~
    `(crip t)
  ?:  &(=(keys kroger) =(zs zips))  state
  %=  state
    kroger     keys
    zips       zs
    stores     ~
    kq         ~
    token      ''
    token-exp  *@da
    refs       (~(rep by refs) |=([[k=@t r=ref] m=(map @t ref)] ?:(=(%kroger src.r) m (~(put by m) k r))))
  ==
::
++  trim-sp
  |=  t=tape
  ^-  tape
  =/  ws  |=(c=@tD |(=(' ' c) =(`@`9 c) =(`@`13 c)))
  (flop (skip-lead (flop (skip-lead t ws)) ws))
++  skip-lead
  |=  [t=tape f=$-(@tD ?)]
  ^-  tape
  ?~  t  ~
  ?.  (f i.t)  t
  $(t t.t)
::
::  +kr-start: a token if ours is stale, else straight to the stores
::
++  kr-start
  ^-  (quip card state-3)
  ?~  kroger  `state
  ?:  =(~ zips)  `state
  ?:  (gth token-exp (add now.bowl ~m2))  kr-go
  =/  auth  (en:base64:mimes:html (as-octs:mimes:html (rap 3 id.u.kroger ':' secret.u.kroger ~)))
  =/  body  'grant_type=client_credentials&scope=product.compact'
  :_  state(busy +(busy))
  :_  ~
  :*  %pass  /get/kr-token  %arvo  %i  %request
      :^  %'POST'  (cat 3 kr-base 'connect/oauth2/token')
        :~  ['authorization' (cat 3 'Basic ' auth)]
            ['content-type' 'application/x-www-form-urlencoded']
            ['accept' 'application/json']
            ['user-agent' 'arizona (urbit)']
        ==
      `(as-octs:mimes:html body)
      *outbound-config:iris
  ==
::
::  +kr-go: find stores near the zips once, then search each store
::
++  kr-go
  ^-  (quip card state-3)
  ?^  stores
    =.  kq  (turn stores |=(s=store id.s))
    fill
  :_  state(busy (add busy (lent zips)))
  %+  turn  zips
  |=  z=@t
  %^  get-with  /get/kr-loc/[z]
    (rap 3 kr-base 'locations?filter.zipCode.near=' z '&filter.limit=' (scot %ud kr-per-zip) ~)
  ~[['authorization' (cat 3 'Bearer ' token)]]
::
++  take-token
  |=  res=(unit json)
  ^-  (quip card state-3)
  =/  t  (str (field (fall res ~) 'access_token'))
  ?~  t  `(fail 'kroger refused the app keys')
  =/  ex  (fall (num (field (fall res ~) 'expires_in')) 1.800)
  =.  token  u.t
  =.  token-exp  (add now.bowl (mul ex ~s1))
  kr-go
::
::  locations: data[] = {locationId, name, address: {city, state}}
::
++  take-locations
  |=  res=(unit json)
  ^+  state
  =/  ds  (field (fall res ~) 'data')
  ?.  ?=([%a *] ds)  (fail 'kroger store search failed')
  =/  new=(list store)
    %+  murn  p.ds
    |=  d=json
    ^-  (unit store)
    =/  id  (str (field d 'locationId'))
    ?~  id  ~
    =/  a  (field d 'address')
    =/  city  (fall (str (field a 'city')) '')
    =/  st  (fall (str (field a 'state')) '')
    `[u.id (rap 3 (fall (str (field d 'name')) 'Kroger') ', ' city ' ' st ~)]
  =.  new  (skip new |=(n=store (lien stores |=(o=store =(id.o id.n)))))
  state(stores (weld stores new), kq (weld kq (turn new |=(n=store id.n))))
::
++  kr-search
  |=  loc=@t
  ^-  card
  %^  get-with  /get/kr-prod/[loc]
    ::  iris decodes the url once and sends spaces raw (a 400), so a space
    ::  in a query is written %2520; it goes out on the wire as %20
    (rap 3 kr-base 'products?filter.term=arizona%2520ginseng&filter.limit=50&filter.locationId=' loc ~)
  ~[['authorization' (cat 3 'Bearer ' token)]]
::
::  products: data[] = {productId, upc, brand, description,
::  items: [{price: {regular, promo}, size}]}; promo is 0 when none
::
++  take-kroger
  |=  [loc=@t res=(unit json)]
  ^+  state
  =/  ds  (field (fall res ~) 'data')
  ?.  ?=([%a *] ds)  (fail 'kroger product search failed')
  =/  where
    =/  s  (skim stores |=(s=store =(id.s loc)))
    ?~(s loc where.i.s)
  =/  new=(list ref)  (murn p.ds (cury kroger-ref [loc where]))
  |-
  ?~  new  state
  =*  r  i.new
  =/  old  (~(get by refs) key.r)
  =?  hist  |(?=(~ old) !=(cents.u.old cents.r))
    (add-hist key.r now.bowl cents.r)
  $(new t.new, refs (~(put by refs) key.r r))
::
++  kroger-ref
  |=  [[loc=@t where=@t] d=json]
  ^-  (unit ref)
  =/  desc  (fall (str (field d 'description')) '')
  =/  lo  (cass (trip desc))
  ?.  ?=(^ (find "arizona" (cass (trip (fall (str (field d 'brand')) '')))))  ~
  ?.  &(?=(^ (find "green tea" lo)) ?=(^ (find "ginseng" lo)))  ~
  ?:  (off-flavor lo)  ~
  =/  is  (field d 'items')
  ?.  ?=([%a ^] is)  ~
  =/  pr  (field i.p.is 'price')
  =/  reg  (biff (nstr (field pr 'regular')) cents)
  =/  pro  (biff (nstr (field pr 'promo')) cents)
  ?~  reg  ~
  ?:  =(0 u.reg)  ~
  =/  sale  &(?=(^ pro) (gth u.pro 0) (lth u.pro u.reg))
  =/  c  ?:(sale (need pro) u.reg)
  =/  [oz=@ud count=@ud]  (size (fall (str (field i.p.is 'size')) ''))
  ::  cans: tall boy through big can
  ?.  &((gte oz 150) (lte oz 240))  ~
  =/  upc  (fall (str (field d 'upc')) (fall (str (field d 'productId')) '?'))
  :-  ~
  :*  (rap 3 'kr:' loc ':' upc ~)
      %kroger
      desc
      where
      ''
      c
      'USD'
      oz
      count
      sale
      &
      now.bowl
  ==
::
::  serpapi
::
++  serp-key
  ^-  (unit @t)
  =/  pax  /(scot %p our.bowl)/[q.byk.bowl]/(scot %da now.bowl)/serp/txt
  ?.  .^(? %cu pax)  ~
  =/  ls  .^(wain %cx pax)
  |-
  ?~  ls  ~
  =/  t  (trip i.ls)
  =/  i  (find ":" t)
  =/  v  (crip (trim-sp ?~(i t (slag +(u.i) t))))
  ?:  =('' v)  $(ls t.ls)
  `v
::
::  +serp-start: google shopping, walmart and amazon, at most once a day
::  (three searches a day fits serpapi's free plan)
::
++  serp-start
  ^-  (quip card state-3)
  =/  k  serp-key
  ?~  k  `state
  ?:  (lth now.bowl (sub (add serp-last serp-every) ~h1))  `state
  =/  url  |=(q=@t (rap 3 serp-base q '&api_key=' u.k ~))
  :_  state(serp-last now.bowl, busy (add busy 3))
  :~  (get `wire`[%get %serp 'google_shopping' ~] (url (rap 3 'engine=google_shopping&gl=us&hl=en&q=' serp-q ~)))
      (get `wire`[%get %serp 'walmart' ~] (url (rap 3 'engine=walmart&query=' serp-q ~)))
      (get `wire`[%get %serp 'amazon' ~] (url (rap 3 'engine=amazon&amazon_domain=amazon.com&k=' serp-q ~)))
  ==
::
::  results: google_shopping.shopping_results[] {title source
::  extracted_price product_link}, walmart.organic_results[] {title
::  primary_offer.offer_price product_page_url}, amazon.organic_results[]
::  {title extracted_price link}
::
++  take-serp
  |=  [engine=@t res=(unit json)]
  ^+  state
  =/  j  (fall res ~)
  =/  ls  (field j ?:(=('google_shopping' engine) 'shopping_results' 'organic_results'))
  ?.  ?=([%a *] ls)  (fail (cat 3 'serpapi failed: ' engine))
  =/  new=(list ref)  (murn p.ls (cury serp-ref engine))
  |-
  ?~  new  state
  =*  r  i.new
  =/  old  (~(get by refs) key.r)
  =?  hist  |(?=(~ old) !=(cents.u.old cents.r))
    (add-hist key.r now.bowl cents.r)
  $(new t.new, refs (~(put by refs) key.r r))
::
++  serp-ref
  |=  [engine=@t d=json]
  ^-  (unit ref)
  =/  title  (fall (str (field d 'title')) '')
  =/  lo  (cass (trip title))
  ?.  ?&  ?=(^ (find "arizona" lo))  ?=(^ (find "green tea" lo))
          ?=(^ (find "ginseng" lo))  !(off-flavor lo)
      ==
    ~
  =/  pr=json
    ?:  =('walmart' engine)  (field (field d 'primary_offer') 'offer_price')
    (field d 'extracted_price')
  =/  c  (biff (nstr pr) cents)
  ?~  c  ~
  =/  [oz=@ud count=@ud]  (size title)
  ?.  &((gte oz 150) (lte oz 240))  ~
  =/  src-name
    ?:  =('walmart' engine)  'Walmart'
    ?:  =('amazon' engine)  'Amazon'
    (fall (str (field d 'source')) 'Google Shopping')
  =/  url
    %-  fall  :_  ''
    ?:  =('walmart' engine)  (str (field d 'product_page_url'))
    ?:  =('amazon' engine)  (str (field d 'link_clean'))
    (str (field d 'product_link'))
  =/  r=ref
    :*  (rap 3 'sp:' engine ':' (scot %uv (mug [title src-name])) ~)
        %serp  title  src-name  url  u.c  'USD'  oz  count  |  &  now.bowl
    ==
  ::  a pack count the title didn't give away reads as a $20 can: drop
  ::  anything outside 30¢..$6 per 22 oz
  ?.  &((gte (bce r) 300) (lte (bce r) 6.000))  ~
  `r
::
::  +off-flavor: not the flagship can (lowercase product name)
::
++  off-flavor
  |=  n=tape
  ^-  ?
  %+  lien
    ^-  (list tape)
    :~  "diet"  "zero"  "lite"  "sugar free"  "decaf"  "mix"  "stix"
        "snack"  "mandarin"  "plum"  "hard"  "spiked"  "powder"  "gallon"
        "pod"  "k-cup"  "ornament"  "sleeve"  "socks"  "plush"  "shirt"
    ==
  |=(b=tape ?=(^ (find b n)))
::
++  add-hist
  |=  [k=@t at=@da c=@ud]
  ^+  hist
  (~(put by hist) k (~(put by (~(gut by hist) k ~)) at c))
::
::  the index
::
::  +bce: big can equivalent, tenths of a cent: price per fl oz * 22
::
++  bce
  |=  r=ref
  ^-  @ud
  ?:  |(=(0 oz.r) =(0 count.r))  0
  (div (mul cents.r 2.200) (mul oz.r count.r))
::
++  counted
  |=  r=ref
  ^-  ?
  ?&  =('USD' cur.r)
      (gth (bce r) 0)
      ?:  =(%store src.r)  live.r
      ::  a kroger store that stopped answering drops out after two days
      ?:  =(%kroger src.r)  (gte seen.r (sub now.bowl ~d2))
      ?:  =(%serp src.r)  (gte seen.r (sub now.bowl serp-days))
      (gte seen.r (sub now.bowl crowd-days))
  ==
::
++  median
  |=  l=(list @ud)
  ^-  @ud
  ?~  l  0
  =/  s  (sort `(list @ud)`l lth)
  =/  n  (lent s)
  ?.  =(0 (mod n 2))  (snag (div n 2) s)
  (div (add (snag (dec (div n 2)) s) (snag (div n 2) s)) 2)
::
++  snapshot
  ^+  state
  =/  rs  (skim ~(val by refs) counted)
  =/  of  |=(s=@tas (median (turn (skim rs |=(r=ref =(s src.r))) bce)))
  =/  s=snap-2
    :*  now.bowl  (median (turn rs bce))  (of %store)  (of %crowd)
        (of %kroger)  (of %serp)  (of %sight)  (lent rs)
    ==
  state(index `(list snap-2)`(scag max-snaps `(list snap-2)`[s index]))
::
::  sightings
::
++  add-sighting
  |=  j=json
  ^+  state
  =/  name  (str (field j 'name'))
  =/  where  (fall (str (field j 'where')) '')
  =/  c  (biff (nstr (field j 'price')) cents)
  =/  oz  (biff (nstr (field j 'oz')) |=(t=@t (bind (cents t) |=(x=@ud (div x 10)))))
  =/  count  (fall (num (field j 'count')) 1)
  =/  d  (biff (str (field j 'date')) ymd)
  ?.  &(?=(^ name) ?=(^ c) ?=(^ oz))  state
  ?:  |(=(0 u.oz) =(0 count) (gth (met 3 u.name) 200) (gth (met 3 where) 200))  state
  =/  key  (cat 3 'me:' (scot %ud next))
  =/  at  (fall d now.bowl)
  =/  r=ref
    [key %sight u.name where '' u.c 'USD' u.oz count | & at]
  =.  next  +(next)
  =.  refs  (~(put by refs) key r)
  =.  hist  (add-hist key at u.c)
  snapshot
::
::  http
::
++  handle
  |=  [eyre-id=@ta req=inbound-request:eyre]
  ^-  (quip card state-3)
  =/  give
    |=  p=simple-payload:http
    (give-simple-payload:app:server eyre-id (~(send fresh bowl req) p))
  =/  rl  (parse-request-line:server url.request.req)
  =/  base=(unit @t)
    ?:  ?=([%apps %arizona *] site.rl)  `'/apps/arizona'
    ?:  ?=([%arizona *] site.rl)  `'/arizona'
    ~
  ?~  base  [(give not-found:gen:server) state]
  =/  site=(list @t)
    ?:  ?=([%apps %arizona *] site.rl)  t.t.site.rl
    ?>(?=(^ site.rl) t.site.rl)
  =*  method  method.request.req
  ::  the page uses relative links, so it needs its trailing slash
  ?:  &(?=(~ site) ?=(%'GET' method))
    [(give [[301 ['location' (cat 3 u.base '/')]~] ~]) state]
  ::  anyone may look; only the owner may change anything
  =/  owner  &(authenticated.req =(src.bowl our.bowl))
  ?:  &(!owner !?=(%'GET' method))  [(give [[403 ~] ~]) state]
  =/  body=json
    ?~  body.request.req  ~
    ?.  (lte p.u.body.request.req 4.096)  ~
    (fall (de:json:html q.u.body.request.req) ~)
  ?+    site  [(give not-found:gen:server) state]
      ~           [(give (ok 'text/html' (file /web/index/html))) state]
      [%$ ~]      [(give (ok 'text/html' (file /web/index/html))) state]
      [%app ~]    [(give (ok 'text/javascript' (file /web/app/js))) state]
      [%style ~]  [(give (ok 'text/css' (file /web/style/css))) state]
      [%icon ~]   [(give (ok 'image/png' (file /web/icon/png))) state]
  ::
      [%api %state ~]
    [(give (json-response:gen:server (state-json owner))) state]
  ::
      [%api %refresh ~]
    ?.  ?=(%'POST' method)  [(give [[405 ~] ~]) state]
    =^  cards  state  refresh
    [(weld cards (give [[204 ~] ~])) state]
  ::
      [%api %sighting ~]
    ?.  ?=(%'POST' method)  [(give [[405 ~] ~]) state]
    =.  state  (add-sighting body)
    [(give (json-response:gen:server (state-json &))) state]
  ::
      [%api %sighting %del ~]
    ?.  ?=(%'POST' method)  [(give [[405 ~] ~]) state]
    =/  k  (fall (str (field body 'key')) '')
    ?.  =('me:' (end [3 3] k))  [(give [[400 ~] ~]) state]
    =.  refs  (~(del by refs) k)
    =.  hist  (~(del by hist) k)
    =.  state  snapshot
    [(give (json-response:gen:server (state-json &))) state]
  ==
::
++  ok
  |=  [type=@t =octs]
  ^-  simple-payload:http
  [[200 ['content-type' type]~] `octs]
++  file
  |=  =path
  ^-  octs
  (as-octs:mimes:html .^(@t %cx (weld /(scot %p our.bowl)/[q.byk.bowl]/(scot %da now.bowl) path)))
::
::  parsing
::
::  +decimal: leading decimal number of a tape, times 10^places, and the rest
::
++  decimal
  |=  [t=tape places=@ud]
  ^-  (unit [@ud tape])
  =/  int  0
  =/  frac  0
  =/  fd  0
  =/  dot  |
  =/  any  |
  |-  ^-  (unit [@ud tape])
  =/  done=(unit [@ud tape])
    ?.  any  ~
    `[(add (mul int (pow 10 places)) (mul frac (pow 10 (sub places fd)))) t]
  ?~  t  done
  ?:  &((gte i.t '0') (lte i.t '9'))
    =/  d  (sub i.t '0')
    ?.  dot  $(int (add (mul 10 int) d), any &, t t.t)
    ?:  (gte fd places)  $(t t.t)
    $(frac (add (mul 10 frac) d), fd +(fd), t t.t)
  ?:  &(=('.' i.t) !dot)  $(dot &, t t.t)
  done
::
++  cents
  |=  t=@t
  ^-  (unit @ud)
  =/  r  (decimal (trip t) 2)
  ?~  r  ~
  ?.  =(~ +.u.r)  ~
  `-.u.r
::
::  +size: fl oz (tenths) and pack count from a title like
::  "Green Tea | 20 oz. Tall Boy / 12-pack"
::
++  size
  |=  title=@t
  ^-  [@ud @ud]
  =/  ts=(list tape)  (tokens (cass (trip title)))
  =/  oz  0
  =/  count  1
  =|  prev=(list tape)                 ::  tokens so far, newest first
  |-  ^-  [@ud @ud]
  ?~  ts  [oz count]
  =/  r  (decimal i.ts 1)
  ?~  r  $(ts t.ts, prev [i.ts prev])
  =/  [n=@ud rest=tape]  u.r
  =/  nxt=tape  ?~(t.ts ~ i.t.ts)
  =?  oz  ?&  =(0 oz)
              ?|  =("oz" (scag 2 rest))
                  =("fl" (scag 2 rest))
                  &(=(~ rest) |(=("oz" (scag 2 nxt)) =("fl" (scag 2 nxt))))
          ==  ==
    n
  =?  count  ?|  =("-pack" rest)  =("-count" rest)
                 =("ct" rest)  =("pk" rest)
                 ?&  =(~ rest)
                     ?|  =("ct" nxt)  =("pk" nxt)  =("pack" nxt)  =("count" nxt)
                         =("cans" nxt)  =("x" nxt)
                 ==  ==
                 ::  "pack of 24"
                 &(=(~ rest) ?=([* * *] prev) =("of" i.prev) =("pack" i.t.prev))
             ==
    (div n 10)
  $(ts t.ts, prev [i.ts prev])
::
++  tokens
  |=  t=tape
  ^-  (list tape)
  =/  seps  (silt " /|(),")
  =|  cur=tape
  =|  out=(list tape)
  |-  ^-  (list tape)
  ?~  t  (flop ?~(cur out [(flop cur) out]))
  ?:  (~(has in seps) i.t)
    $(t t.t, cur ~, out ?~(cur out [(flop cur) out]))
  $(t t.t, cur [i.t cur])
::
++  ymd
  |=  t=@t
  ^-  (unit @da)
  =/  r  (rush (end [3 10] t) ;~((glue hep) dem dem dem))
  ?~  r  ~
  =/  [y=@ud m=@ud d=@ud]  u.r
  ?.  &((gte m 1) (lte m 12) (gte d 1) (lte d 31) (gte y 1.970))  ~
  `(year [[& y] m [d 0 0 0 ~]])
::
::  json
::
++  field
  |=  [j=json k=@t]
  ^-  json
  ?.  ?=([%o *] j)  ~
  (fall (~(get by p.j) k) ~)
++  num
  |=  j=json
  ^-  (unit @ud)
  ?.  ?=([%n *] j)  ~
  (rush p.j dem)
++  str
  |=  j=json
  ^-  (unit @t)
  ?.(?=([%s *] j) ~ `p.j)
::  number or string, as text
++  nstr
  |=  j=json
  ^-  (unit @t)
  ?+  j  ~
    [%n *]  `p.j
    [%s *]  `p.j
  ==
::
++  state-json
  |=  owner=?
  ^-  json
  =,  enjs:format
  %-  pairs
  :~  ship+s+(scot %p our.bowl)
      owner+b+owner
      last+?:(=(*@da last) ~ (sect last))
      next+?~(timer ~ (sect u.timer))
      busy+(numb :(add busy (lent codes) (lent kq)))
      :-  %kroger
      %-  pairs
      :~  on+b+?=(^ kroger)
          stores+a+(turn stores |=(s=store (pairs ~[id+s+id.s where+s+where.s])))
          token+b+(gth token-exp now.bowl)
      ==
      :-  %serp
      (pairs ~[on+b+?=(^ serp-key) last+?:(=(*@da serp-last) ~ (sect serp-last))])
      cpi1992+(numb cpi-1992)
      :-  %cpi
      :-  %a
      %+  turn  (sort ~(tap by cpi) |=([a=[@da @ud] b=[@da @ud]] (lth -.a -.b)))
      |=([at=@da v=@ud] a+~[(sect at) (numb v)])
      error+s+error
      :-  %refs
      :-  %a
      %+  turn  ~(val by refs)
      |=  r=ref
      %-  pairs
      :~  key+s+key.r
          src+s+src.r
          name+s+name.r
          where+s+where.r
          url+s+url.r
          cents+(numb cents.r)
          cur+s+cur.r
          oz+(numb oz.r)
          count+(numb count.r)
          sale+b+sale.r
          live+b+live.r
          seen+(sect seen.r)
          bce+(numb (bce r))
          in+b+(counted r)
      ==
      :-  %hist
      %-  pairs
      %+  turn  ~(tap by hist)
      |=  [k=@t m=(map @da @ud)]
      :-  k
      :-  %a
      %+  turn  (sort ~(tap by m) |=([a=[@da @ud] b=[@da @ud]] (lth -.a -.b)))
      |=([at=@da c=@ud] a+~[(sect at) (numb c)])
      :-  %index
      :-  %a
      %+  turn  (flop index)
      |=  s=snap-2
      :-  %a
      :~  (sect at.s)  (numb all.s)  (numb store.s)  (numb crowd.s)
          (numb sight.s)  (numb n.s)  (numb kroger.s)  (numb serp.s)
      ==
  ==
--
