# com.apicatalog.titanium.json.ld

Re-packages `com.apicatalog:titanium-json-ld` as an OSGi bundle.

## Why this stays at 1.7.0

**Do not upgrade to titanium-json-ld 2.0.0**, although it is the current release on Maven Central.
The version here is held deliberately, to stay consistent with the `org.apache.jena.*` wrappers.

`org.apache.jena.arq` is built against the titanium 1.x API. Its generated manifest imports:

```
com.apicatalog.jsonld
com.apicatalog.jsonld.api
com.apicatalog.jsonld.document
com.apicatalog.jsonld.serialization
com.apicatalog.rdf.api
```

Titanium 2.0.0 **deletes** `jsonld.api`, `jsonld.document` and `jsonld.serialization`, along with
the whole `com.apicatalog.rdf.*` tree. It also moves the former `jsonld.http` and `jsonld.uri`
packages into a new `com.apicatalog.web.*` namespace, drops `jakarta.json` in favour of its own
tree-io abstraction, and raises the execution environment from JavaSE 11 to JavaSE 21. Upgrading
would therefore leave `org.apache.jena.arq` unable to resolve.

jena-arq 6.3.0 — the version wrapped here — is the latest Apache Jena release, so this is blocked
upstream rather than by anything in this workspace.

Downstream, `dcat.atlas` pins `com.apicatalog.titanium.json.ld;version='[1.7.0,1.7.1)'` in its
runtime and test bndruns, builds `org.eclipse.fennec.dcat.atlas.impl` against all five titanium
wrappers, and uses the 1.x API directly (`jsonld.document.Document`, `JsonDocument`,
`RdfDocument`, `com.apicatalog.rdf.RdfDataset` — all removed in 2.0.0).

**The trigger to revisit is Apache Jena adopting titanium 2.x, not a new version appearing on
Central.** When that happens, the whole titanium set moves together.

## The set

These five wrappers are versioned as a group, to match what jena-arq expects:

| Wrapper | Version |
|---|---|
| `com.apicatalog.titanium.json.ld` | 1.7.0 |
| `com.apicatalog.titanium.rdf.api` | 1.0.0 |
| `com.apicatalog.titanium.rdf.n.quads` | 1.0.2 |
| `com.apicatalog.titanium.jcs` | 2.0.0 |
| `com.apicatalog.titanium.tree.io.api` | 0.14.0 |
