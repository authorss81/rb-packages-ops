test "haversine_distance returns zero for identical points"
    import math_geo_distance to Geo
    expect Geo.haversine_distance(48.8566, 2.3522, 48.8566, 2.3522) to be 0
    expect Geo.haversine_distance(0, 0, 0, 0) to be 0
    expect Geo.haversine_distance(-90, 0, -90, 0) to be 0
end

test "haversine_distance computes London to Paris within expected range"
    import math_geo_distance to Geo
    set d to Geo.haversine_distance(51.5074, -0.1278, 48.8566, 2.3522)
    expect d > 343000 to be yes
    expect d < 344000 to be yes
end

test "haversine_distance is symmetric"
    import math_geo_distance to Geo
    set a to Geo.haversine_distance(51.5074, -0.1278, 48.8566, 2.3522)
    set b to Geo.haversine_distance(48.8566, 2.3522, 51.5074, -0.1278)
    expect (a - b) < 0.001 to be yes
    expect (a - b) > -0.001 to be yes
end

test "haversine_distance one degree east on equator is about 111195 meters"
    import math_geo_distance to Geo
    set d to Geo.haversine_distance(0, 0, 0, 1)
    expect d > 111100 to be yes
    expect d < 111300 to be yes
end

test "haversine_distance one degree north on prime meridian is about 111195 meters"
    import math_geo_distance to Geo
    set d to Geo.haversine_distance(0, 0, 1, 0)
    expect d > 111100 to be yes
    expect d < 111300 to be yes
end

test "haversine_distance handles antipodal points near half circumference"
    import math_geo_distance to Geo
    set d to Geo.haversine_distance(0, 0, 0, 180)
    expect d > 20015000 to be yes
    expect d < 20016000 to be yes
end

test "haversine_distance handles cross-hemisphere distances"
    import math_geo_distance to Geo
    set d to Geo.haversine_distance(-33.8688, 151.2093, 40.7128, -74.0060)
    expect d > 15980000 to be yes
    expect d < 16010000 to be yes
end

test "haversine_distance rejects invalid latitude"
    import math_geo_distance to Geo
    set caught to no
    try
        set d to Geo.haversine_distance(91, 0, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "haversine_distance rejects invalid longitude"
    import math_geo_distance to Geo
    set caught to no
    try
        set d to Geo.haversine_distance(0, 181, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "haversine_distance rejects non-number input"
    import math_geo_distance to Geo
    set caught to no
    try
        set d to Geo.haversine_distance("a", 0, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "initial_bearing returns 0 for identical points"
    import math_geo_distance to Geo
    expect Geo.initial_bearing(10, 20, 10, 20) to be 0
end

test "initial_bearing due east is 90 degrees"
    import math_geo_distance to Geo
    set b to Geo.initial_bearing(0, 0, 0, 1)
    expect b > 89.999 to be yes
    expect b < 90.001 to be yes
end

test "initial_bearing due west is 270 degrees"
    import math_geo_distance to Geo
    set b to Geo.initial_bearing(0, 0, 0, -1)
    expect b > 269.999 to be yes
    expect b < 270.001 to be yes
end

test "initial_bearing due north is 0 degrees"
    import math_geo_distance to Geo
    set b to Geo.initial_bearing(0, 0, 1, 0)
    expect b > -0.001 to be yes
    expect b < 0.001 to be yes
end

test "initial_bearing due south is 180 degrees"
    import math_geo_distance to Geo
    set b to Geo.initial_bearing(0, 0, -1, 0)
    expect b > 179.999 to be yes
    expect b < 180.001 to be yes
end

test "initial_bearing returns normalized range for southwest direction"
    import math_geo_distance to Geo
    set b to Geo.initial_bearing(0, 0, -1, -1)
    expect b >= 0 to be yes
    expect b < 360 to be yes
    expect b > 224 to be yes
    expect b < 226 to be yes
end

test "initial_bearing rejects invalid coordinates"
    import math_geo_distance to Geo
    set caught to no
    try
        set b to Geo.initial_bearing(100, 0, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "destination_point moves east along equator by about one degree"
    import math_geo_distance to Geo
    set p to Geo.destination_point(0, 0, 90, 111195.08372419143)
    expect p.latitude > -0.0001 to be yes
    expect p.latitude < 0.0001 to be yes
    expect p.longitude > 0.999 to be yes
    expect p.longitude < 1.001 to be yes
end

test "destination_point moves north along prime meridian by about one degree"
    import math_geo_distance to Geo
    set p to Geo.destination_point(0, 0, 0, 111195.08372419143)
    expect p.latitude > 0.999 to be yes
    expect p.latitude < 1.001 to be yes
    expect p.longitude > -0.0001 to be yes
    expect p.longitude < 0.0001 to be yes
end

test "destination_point with zero distance returns start point"
    import math_geo_distance to Geo
    set p to Geo.destination_point(51.5074, -0.1278, 45, 0)
    expect p.latitude > 51.5073 to be yes
    expect p.latitude < 51.5075 to be yes
    expect p.longitude > -0.1279 to be yes
    expect p.longitude < -0.1277 to be yes
end

test "destination_point normalizes longitude across antimeridian"
    import math_geo_distance to Geo
    set p to Geo.destination_point(0, 179.5, 90, 111195.08372419143)
    expect p.longitude > -180 to be yes
    expect p.longitude <= 180 to be yes
    expect p.longitude < -179.4 to be yes
    expect p.longitude > -179.6 to be yes
end

test "destination_point round trip matches haversine distance"
    import math_geo_distance to Geo
    set start_lat to 48.8566
    set start_lon to 2.3522
    set bearing to 33
    set distance to 123456
    set p to Geo.destination_point(start_lat, start_lon, bearing, distance)
    set d to Geo.haversine_distance(start_lat, start_lon, p.latitude, p.longitude)
    expect d > 123455.9 to be yes
    expect d < 123456.1 to be yes
end

test "destination_point rejects negative distance"
    import math_geo_distance to Geo
    set caught to no
    try
        set p to Geo.destination_point(0, 0, 90, -1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "destination_point rejects invalid bearing type"
    import math_geo_distance to Geo
    set caught to no
    try
        set p to Geo.destination_point(0, 0, "north", 100)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "vincenty_distance returns zero for identical points"
    import math_geo_distance to Geo
    expect Geo.vincenty_distance(48.8566, 2.3522, 48.8566, 2.3522) to be 0
    expect Geo.vincenty_distance(0, 0, 0, 0) to be 0
end

test "vincenty_distance computes London to Paris within expected range"
    import math_geo_distance to Geo
    set d to Geo.vincenty_distance(51.5074, -0.1278, 48.8566, 2.3522)
    expect d > 343400 to be yes
    expect d < 344000 to be yes
end

test "vincenty_distance is symmetric"
    import math_geo_distance to Geo
    set a to Geo.vincenty_distance(51.5074, -0.1278, 48.8566, 2.3522)
    set b to Geo.vincenty_distance(48.8566, 2.3522, 51.5074, -0.1278)
    expect (a - b) < 0.001 to be yes
    expect (a - b) > -0.001 to be yes
end

test "vincenty_distance matches known NYC to London geodesic"
    import math_geo_distance to Geo
    set d to Geo.vincenty_distance(40.7128, -74.0060, 51.5074, -0.1278)
    expect d > 5584000 to be yes
    expect d < 5586000 to be yes
end

test "vincenty_distance handles equator one degree"
    import math_geo_distance to Geo
    set d to Geo.vincenty_distance(0, 0, 0, 1)
    expect d > 111319 to be yes
    expect d < 111321 to be yes
end

test "vincenty_distance handles near-antipodal points via fallback"
    import math_geo_distance to Geo
    set d to Geo.vincenty_distance(0, 0, 0, 180)
    expect d > 20015000 to be yes
    expect d < 20040000 to be yes
end

test "vincenty_distance rejects invalid latitude"
    import math_geo_distance to Geo
    set caught to no
    try
        set d to Geo.vincenty_distance(-91, 0, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "vincenty_distance agrees with haversine within 0.5 percent for typical distances"
    import math_geo_distance to Geo
    set h to Geo.haversine_distance(35.6762, 139.6503, 37.7749, -122.4194)
    set v to Geo.vincenty_distance(35.6762, 139.6503, 37.7749, -122.4194)
    set diff to h - v
    if diff < 0 then
        set diff to 0 - diff
    end
    set ratio to diff / v
    expect ratio < 0.005 to be yes
end

test "haversine_distance treats antimeridian-equivalent points as identical"
    import math_geo_distance to Geo
    expect Geo.haversine_distance(0, 180, 0, -180) to be 0
    expect Geo.haversine_distance(10, 180, 10, -180) to be 0
end

test "haversine_distance treats same-pole points as identical"
    import math_geo_distance to Geo
    expect Geo.haversine_distance(90, 0, 90, 90) to be 0
    expect Geo.haversine_distance(-90, 0, -90, 123) to be 0
end

test "haversine_distance handles coordinate boundaries"
    import math_geo_distance to Geo
    expect Geo.haversine_distance(90, 180, 90, -180) to be 0
    expect Geo.haversine_distance(-90, 180, -90, -180) to be 0
    set d to Geo.haversine_distance(0, 180, 0, -179)
    expect d > 111100 to be yes
    expect d < 111300 to be yes
end

test "haversine_distance returns near-zero for very close points"
    import math_geo_distance to Geo
    set d to Geo.haversine_distance(0, 0, 0, 0.000001)
    expect d > 0 to be yes
    expect d < 1 to be yes
end

test "haversine_distance rejects non-finite input"
    import math_geo_distance to Geo
    set caught to no
    try
        set d to Geo.haversine_distance(1e309, 0, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "initial_bearing treats antimeridian-equivalent points as identical"
    import math_geo_distance to Geo
    expect Geo.initial_bearing(0, 180, 0, -180) to be 0
    expect Geo.initial_bearing(10, 180, 10, -180) to be 0
end

test "initial_bearing treats same-pole points as identical"
    import math_geo_distance to Geo
    expect Geo.initial_bearing(90, 0, 90, 90) to be 0
    expect Geo.initial_bearing(-90, 0, -90, 45) to be 0
end

test "initial_bearing stays within normalized range for tiny negative azimuth"
    import math_geo_distance to Geo
    set b to Geo.initial_bearing(0, 0, 89.9999999, -0.0000000000001)
    expect b >= 0 to be yes
    expect b < 360 to be yes
end

test "initial_bearing handles antimeridian crossing"
    import math_geo_distance to Geo
    set b to Geo.initial_bearing(0, 180, 0, -179)
    expect b > 89.999 to be yes
    expect b < 90.001 to be yes
end

test "initial_bearing rejects invalid longitude"
    import math_geo_distance to Geo
    set caught to no
    try
        set b to Geo.initial_bearing(0, 181, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "initial_bearing rejects non-number input"
    import math_geo_distance to Geo
    set caught to no
    try
        set b to Geo.initial_bearing(0, "east", 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "initial_bearing rejects non-finite input"
    import math_geo_distance to Geo
    set caught to no
    try
        set b to Geo.initial_bearing(1e309, 0, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "destination_point rejects invalid start latitude"
    import math_geo_distance to Geo
    set caught to no
    try
        set p to Geo.destination_point(91, 0, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "destination_point rejects invalid start longitude"
    import math_geo_distance to Geo
    set caught to no
    try
        set p to Geo.destination_point(0, -181, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "destination_point rejects non-number distance"
    import math_geo_distance to Geo
    set caught to no
    try
        set p to Geo.destination_point(0, 0, 0, "far")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "destination_point rejects non-finite distance"
    import math_geo_distance to Geo
    set caught to no
    try
        set p to Geo.destination_point(0, 0, 0, 1e309)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "destination_point rejects non-finite bearing"
    import math_geo_distance to Geo
    set caught to no
    try
        set p to Geo.destination_point(0, 0, 1e309, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "destination_point handles the north pole"
    import math_geo_distance to Geo
    set p to Geo.destination_point(90, 0, 180, 111195.08372419143)
    expect p.latitude > 88.9 to be yes
    expect p.latitude < 89.1 to be yes
    expect p.longitude >= -180 to be yes
    expect p.longitude <= 180 to be yes
end

test "destination_point handles the south pole"
    import math_geo_distance to Geo
    set p to Geo.destination_point(-90, 0, 0, 111195.08372419143)
    expect p.latitude > -89.1 to be yes
    expect p.latitude < -88.9 to be yes
    expect p.longitude >= -180 to be yes
    expect p.longitude <= 180 to be yes
end

test "destination_point normalizes longitude from antimeridian boundary"
    import math_geo_distance to Geo
    set p to Geo.destination_point(0, 180, 90, 111195.08372419143)
    expect p.longitude > -179.1 to be yes
    expect p.longitude < -178.9 to be yes
end

test "vincenty_distance treats antimeridian-equivalent points as identical"
    import math_geo_distance to Geo
    expect Geo.vincenty_distance(0, 180, 0, -180) to be 0
    expect Geo.vincenty_distance(10, 180, 10, -180) to be 0
end

test "vincenty_distance treats same-pole points as identical"
    import math_geo_distance to Geo
    expect Geo.vincenty_distance(90, 0, 90, 90) to be 0
    expect Geo.vincenty_distance(-90, 0, -90, 123) to be 0
end

test "vincenty_distance handles coordinate boundaries"
    import math_geo_distance to Geo
    expect Geo.vincenty_distance(90, 180, 90, -180) to be 0
    expect Geo.vincenty_distance(-90, 180, -90, -180) to be 0
    set d to Geo.vincenty_distance(0, 180, 0, -179)
    expect d > 111300 to be yes
    expect d < 111400 to be yes
end

test "vincenty_distance returns near-zero for very close points"
    import math_geo_distance to Geo
    set d to Geo.vincenty_distance(0, 0, 0, 0.000001)
    expect d > 0 to be yes
    expect d < 1 to be yes
end

test "vincenty_distance rejects invalid longitude"
    import math_geo_distance to Geo
    set caught to no
    try
        set d to Geo.vincenty_distance(0, 181, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "vincenty_distance rejects non-number input"
    import math_geo_distance to Geo
    set caught to no
    try
        set d to Geo.vincenty_distance(0, 0, "north", 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "vincenty_distance rejects non-finite input"
    import math_geo_distance to Geo
    set caught to no
    try
        set d to Geo.vincenty_distance(1e309, 0, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
