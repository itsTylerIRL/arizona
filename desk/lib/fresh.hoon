::  fresh: let browsers keep what hasn't changed
::
::    pass every reply through +send.  in a page, "?v=~V" becomes the version
::    of the desk: a file asked for by that address is kept and not asked for
::    again until the desk changes.  anything else that can be cached gets an
::    etag, and a browser that has it already is told so instead of sent it.
::    replies that set their own cache-control are left alone.
::
|_  [=bowl:gall req=inbound-request:eyre]
::  +version: when this desk last changed
::
++  version
  ^-  tape
  =/  c  .^(cass:clay %cw /(scot %p our.bowl)/[q.byk.bowl]/(scot %da now.bowl))
  ((x-co:co 1) (rsh [0 48] da.c))
::
++  fill
  |=  page=octs
  ^-  octs
  =/  t=tape  (trip q.page)
  ?~  (find "?v=~V" t)  page
  =/  v  version
  =|  out=(list @t)
  |-  ^-  octs
  =/  i  (find "?v=~V" t)
  ?~  i  (as-octs:mimes:html (rap 3 (flop [(crip t) out])))
  $(t (slag (add 5 u.i) t), out [(crip :(weld (scag u.i t) "?v=" v)) out])
::  +named: was it asked for by its version, and is that still the one?
::
++  named
  ^-  ?
  =/  u  (trip url.request.req)
  =/  i  (find "?v=" u)
  ?~  i  |
  =((slag (add 3 u.i) u) version)
::
++  send
  |=  p=simple-payload:http
  ^-  simple-payload:http
  ?.  ?=(%'GET' method.request.req)  p
  ?.  =(200 status-code.response-header.p)  p
  ?~  data.p  p
  =/  hed  headers.response-header.p
  =/  how  (get-header:http 'cache-control' hed)
  ?.  |(?=(~ how) =('no-cache' u.how))  p
  =/  type  (fall (get-header:http 'content-type' hed) '')
  =/  body=octs  ?.(=('text/html' (end [3 9] type)) u.data.p (fill u.data.p))
  =.  hed  (skip hed |=([k=@t *] =('cache-control' k)))
  ?:  named
    [[200 [['cache-control' 'private, max-age=31536000, immutable'] hed]] `body]
  =/  tag=tape  ((x-co:co 1) (end [3 16] (shay p.body q.body)))
  =.  hed  [['etag' (crip "\"{tag}\"")] ['cache-control' 'no-cache'] hed]
  =/  had  (get-header:http 'if-none-match' header-list.request.req)
  ::  a proxy may have marked it weak (W/"..."), so look for it anywhere in there
  ::
  ?:  &(?=(^ had) ?=(^ (find tag (trip u.had))))
    [[304 hed] ~]
  [[200 hed] `body]
--
