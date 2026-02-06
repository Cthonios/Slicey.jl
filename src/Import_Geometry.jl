using FileIO
using GeoIO
using MeshIO

function imprt_geo(geometry_file)
    FileIO.load(geometry_file)
end


# for i in 1:12
#     println(geo[i][1][1])
# end