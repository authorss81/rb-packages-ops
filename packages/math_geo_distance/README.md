# math_geo_distance

Pure Redblue geographic distance and bearing calculations on WGS-84. Provides
the spherical haversine distance, the ellipsoidal Vincenty inverse distance,
initial bearing, and destination-point projection. No FFI, C shim, or host
dependency.

Concept id: `math_math_geo_distance`

The canonical module entry is `src/math_geo_distance.rbl`; a byte-identical
`src/math_geo_distance.rb` is kept for legacy import resolution.

## Install and import

```redblue
import math_geo_distance to Geo

set km to Geo.haversine_distance(48.8566, 2.3522, 51.5074, -0.1278)
```

## Coordinates

Coordinates are decimal degrees: latitude in `[-90, 90]`, longitude in
`[-180, 180]`. Longitudes outside this range are not normalized; inputs are
validated and invalid values raise a runtime error. Non-number, non-finite,
and out-of-range values are rejected before any arithmetic, and the module
remains usable after a caught error.

Equivalent bearings are normalized modulo `360` before projection, so
`-90`, `270`, `450`, and `-270` produce the same destination. Longitude
differences are normalized across the antimeridian, and destination longitudes
are always returned in `(-180, 180]` with signed zero mapped to `0`.

## API

### `haversine_distance(lat1, lon1, lat2, lon2)`

Great-circle distance in meters using a spherical Earth radius of `6371008.8 m`
(mean Earth radius, IUGG). Suitable for most distance needs; fast and stable.

```redblue
set d to Geo.haversine_distance(0, 0, 0, 1)
```

### `vincenty_distance(lat1, lon1, lat2, lon2)`

Geodesic distance in meters on the WGS-84 ellipsoid using Vincenty's inverse
formula. More accurate than haversine over long distances and near-polar
routes. For nearly antipodal points where the iterative formula does not
converge, or if the computed ellipsoidal result is non-finite or negative, it
falls back to the haversine distance.

```redblue
set d to Geo.vincenty_distance(48.8566, 2.3522, 51.5074, -0.1278)
```

### `initial_bearing(lat1, lon1, lat2, lon2)`

Initial forward azimuth in degrees clockwise from true north, normalized to
`[0, 360)`. For identical points the bearing is `0`.

```redblue
set b to Geo.initial_bearing(0, 0, 0, 1)
# 90.0 (due east)
```

### `destination_point(lat, lon, bearing_deg, distance_m)`

Projects a point from a start position along an initial bearing (degrees) for a
given distance (meters) on the spherical Earth. Returns a record
`{latitude, longitude}` in decimal degrees with longitude normalized to
`(-180, 180]`.

```redblue
set p to Geo.destination_point(0, 0, 90, 111195.08)
# {latitude: 0.0, longitude: ~1.0}
```

A zero distance returns the start latitude exactly and the start longitude
normalized to `(-180, 180]`, independent of the bearing.

At an exact pole every longitude denotes the same physical point and the
general projection becomes singular, so the returned longitude uses the finite
limit of that formula: `normalize(lon + 180 - bearing)` from the north pole and
`normalize(lon + bearing)` from the south pole, in `(-180, 180]`. If the path is
longer than half a circumference it crosses the opposite pole and the longitude
advances by another 180 degrees. The returned latitude still reflects the
requested distance along the departure meridian. This makes polar projections
deterministic, consistent with `initial_bearing`, and stable for equivalent
bearings such as `-90`, `270`, and `450`.

## Notes

- Distances are meters.
- Haversine and destination use spherical radius `6371008.8 m`.
- Vincenty uses WGS-84 (`a=6378137.0`, `f=1/298.257223563`, `b=6356752.314245`).
- Vincenty reduced latitudes use `atan2` internally so exact and near-polar
  inputs do not divide by a near-zero cosine.
- Inverse trig is implemented locally (no `atan2`/`asin`/`acos` in Redblue math).
